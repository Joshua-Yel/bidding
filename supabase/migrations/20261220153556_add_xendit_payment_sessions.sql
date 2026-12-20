-- Xendit hosted Payment Session integration.
-- Only service-role Edge Functions may create or finalize payment records.

create table if not exists public.xendit_webhook_events (
  event_key text primary key,
  event_type text not null,
  order_id uuid references public.orders(id) on delete set null,
  session_id text,
  payment_id text,
  outcome text not null default 'RECEIVED'
    check (outcome in ('RECEIVED', 'PROCESSED', 'REVIEW')),
  payload jsonb not null default '{}'::jsonb,
  error_message text,
  received_at timestamptz not null default now(),
  processed_at timestamptz
);

alter table public.xendit_webhook_events enable row level security;
revoke all on table public.xendit_webhook_events from public, anon, authenticated;

-- An order may have one live/captured Xendit payment attempt. Failed attempts
-- can be retried without deleting the audit record of the earlier attempt.
create unique index if not exists payments_one_active_xendit_attempt_per_order
  on public.payments(order_id)
  where provider = 'XENDIT' and status in ('PENDING', 'AUTHORIZED', 'CAPTURED');

create or replace function public.finalize_xendit_payment(
  p_event_key text,
  p_event_type text,
  p_order_id uuid,
  p_session_id text,
  p_payment_id text,
  p_outcome text,
  p_amount_minor bigint,
  p_currency text,
  p_payload jsonb default '{}'::jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $function$
declare
  v_payment public.payments%rowtype;
  v_order public.orders%rowtype;
  v_rows integer;
begin
  if auth.role() <> 'service_role' then
    raise exception 'Service role required';
  end if;

  if p_event_key is null or length(p_event_key) < 8
     or p_event_type is null or p_order_id is null
     or p_session_id is null
     or p_outcome not in ('CAPTURED', 'FAILED', 'REVIEW') then
    raise exception 'Invalid Xendit payment event';
  end if;

  insert into public.xendit_webhook_events(
    event_key, event_type, order_id, session_id, payment_id, outcome, payload
  ) values (
    p_event_key, p_event_type, p_order_id, p_session_id, p_payment_id, 'RECEIVED',
    coalesce(p_payload, '{}'::jsonb)
  )
  on conflict (event_key) do nothing;

  get diagnostics v_rows = row_count;
  if v_rows = 0 then
    return jsonb_build_object('success', true, 'duplicate', true);
  end if;

  select * into v_payment
  from public.payments
  where order_id = p_order_id
    and provider = 'XENDIT'
    and provider_reference = p_session_id
  for update;

  if not found then
    update public.xendit_webhook_events
    set outcome = 'REVIEW', error_message = 'No matching Xendit payment attempt',
        processed_at = now()
    where event_key = p_event_key;
    return jsonb_build_object('success', false, 'review_required', true);
  end if;

  select * into v_order
  from public.orders
  where id = p_order_id
  for update;

  if not found then
    update public.xendit_webhook_events
    set outcome = 'REVIEW', error_message = 'Order no longer exists',
        processed_at = now()
    where event_key = p_event_key;
    return jsonb_build_object('success', false, 'review_required', true);
  end if;

  if p_outcome = 'REVIEW' then
    update public.xendit_webhook_events
    set outcome = 'REVIEW', error_message = 'Provider payment details did not pass verification',
        processed_at = now()
    where event_key = p_event_key;
    return jsonb_build_object('success', false, 'review_required', true);
  end if;

  if p_outcome = 'FAILED' then
    if v_payment.status = 'PENDING' then
      update public.payments
      set status = 'FAILED',
          provider_payload = coalesce(provider_payload, '{}'::jsonb) || coalesce(p_payload, '{}'::jsonb),
          updated_at = now()
      where id = v_payment.id;
    end if;

    update public.xendit_webhook_events
    set outcome = 'PROCESSED', processed_at = now()
    where event_key = p_event_key;
    return jsonb_build_object('success', true, 'payment_status', v_payment.status);
  end if;

  if v_payment.status = 'CAPTURED' then
    if v_payment.provider_payload->>'payment_id' = p_payment_id then
      update public.xendit_webhook_events
      set outcome = 'PROCESSED', processed_at = now()
      where event_key = p_event_key;
      return jsonb_build_object('success', true, 'duplicate', true, 'payment_status', 'CAPTURED');
    end if;

    update public.xendit_webhook_events
    set outcome = 'REVIEW', error_message = 'A different payment was already captured for this order',
        processed_at = now()
    where event_key = p_event_key;
    return jsonb_build_object('success', false, 'review_required', true);
  end if;

  if v_payment.status <> 'PENDING'
     or v_order.status <> 'PENDING_PAYMENT'
     or p_payment_id is null
     or p_amount_minor is null
     or p_amount_minor <> v_payment.amount_minor
     or p_amount_minor <> (v_order.item_subtotal_minor + v_order.shipping_minor)
     or upper(coalesce(p_currency, '')) <> v_payment.currency::text
     or upper(coalesce(p_currency, '')) <> v_order.currency::text then
    update public.xendit_webhook_events
    set outcome = 'REVIEW', error_message = 'Payment amount, currency, or order state mismatch',
        processed_at = now()
    where event_key = p_event_key;
    return jsonb_build_object('success', false, 'review_required', true);
  end if;

  update public.payments
  set status = 'CAPTURED',
      confirmed_at = now(),
      provider_payload = coalesce(provider_payload, '{}'::jsonb) || coalesce(p_payload, '{}'::jsonb),
      updated_at = now()
  where id = v_payment.id;

  update public.orders
  set status = 'PAID', paid_at = now(), updated_at = now()
  where id = p_order_id and status = 'PENDING_PAYMENT';

  update public.inventory_reservations
  set status = 'CONSUMED'
  where order_id = p_order_id and status = 'ACTIVE';

  if v_order.auction_id is not null then
    update public.auctions
    set status = 'PAYMENT_COMPLETED', version = version + 1, updated_at = now()
    where id = v_order.auction_id and status = 'AWAITING_PAYMENT';
  end if;

  update public.xendit_webhook_events
  set outcome = 'PROCESSED', processed_at = now()
  where event_key = p_event_key;

  return jsonb_build_object('success', true, 'payment_status', 'CAPTURED', 'order_status', 'PAID');
end;
$function$;

revoke all on function public.finalize_xendit_payment(text,text,uuid,text,text,text,bigint,text,jsonb) from public, anon, authenticated;
grant execute on function public.finalize_xendit_payment(text,text,uuid,text,text,text,bigint,text,jsonb) to service_role;
