-- Collect fulfillment details and finalize shipping price before checkout.
alter table public.orders
  add column if not exists shipping_quote_minor bigint,
  add column if not exists shipping_quote_status text not null default 'NOT_REQUIRED',
  add column if not exists shipping_quote_note text,
  add column if not exists shipping_quoted_at timestamptz,
  add column if not exists shipping_quote_accepted_at timestamptz;

alter table public.orders
  drop constraint if exists orders_shipping_quote_minor_check,
  add constraint orders_shipping_quote_minor_check
    check (shipping_quote_minor is null or shipping_quote_minor >= 0),
  drop constraint if exists orders_shipping_quote_status_check,
  add constraint orders_shipping_quote_status_check
    check (shipping_quote_status in ('NOT_REQUIRED','REQUESTED','QUOTED','ACCEPTED'));

create or replace function public.buyer_set_order_fulfillment(
  p_order_id uuid, p_method text, p_address jsonb default null
) returns jsonb
language plpgsql security definer set search_path=public
as $$
declare
  v_user uuid := auth.uid();
  v_order public.orders%rowtype;
  v_address jsonb;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if upper(coalesce(p_method,'')) not in ('SHIP','PICKUP') then raise exception 'Choose shipping or pickup'; end if;
  select * into v_order from public.orders where id=p_order_id for update;
  if not found then raise exception 'Order not found'; end if;
  if v_order.buyer_id <> v_user then raise exception 'Only the buyer can choose fulfillment'; end if;
  if v_order.status <> 'PENDING_PAYMENT' then raise exception 'Fulfillment must be selected before payment'; end if;
  if exists(select 1 from public.shipments where order_id=p_order_id) then raise exception 'Fulfillment has already started'; end if;
  if exists(select 1 from public.payments where order_id=p_order_id
            and provider='XENDIT' and status in ('PENDING','AUTHORIZED')) then
    raise exception 'An active checkout session exists. Complete it or wait for it to expire before changing fulfillment';
  end if;
  if v_order.payment_due_at is not null and v_order.payment_due_at <= clock_timestamp() then
    raise exception 'The payment deadline has passed';
  end if;

  if upper(p_method)='SHIP' then
    if p_address is null or jsonb_typeof(p_address) is distinct from 'object'
      or nullif(btrim(p_address->>'recipient_name'),'') is null
      or nullif(btrim(p_address->>'phone'),'') is null
      or nullif(btrim(p_address->>'address_line_1'),'') is null
      or nullif(btrim(p_address->>'city'),'') is null
      or nullif(btrim(p_address->>'province'),'') is null then
      raise exception 'Complete the recipient, phone, street, city, and province fields';
    end if;
    v_address := jsonb_build_object(
      'recipient_name',left(btrim(p_address->>'recipient_name'),120),
      'phone',left(btrim(p_address->>'phone'),40),
      'address_line_1',left(btrim(p_address->>'address_line_1'),240),
      'address_line_2',left(btrim(coalesce(p_address->>'address_line_2','')),240),
      'barangay',left(btrim(coalesce(p_address->>'barangay','')),120),
      'city',left(btrim(p_address->>'city'),120),
      'province',left(btrim(p_address->>'province'),120),
      'postal_code',left(btrim(coalesce(p_address->>'postal_code','')),20),
      'country','PH'
    );
    update public.orders set fulfillment_method='SHIP',shipping_address_snapshot=v_address,
      shipping_minor=0,shipping_quote_minor=null,shipping_quote_status='REQUESTED',
      shipping_quote_note=null,shipping_quoted_at=null,shipping_quote_accepted_at=null,
      payment_due_at=null,updated_at=clock_timestamp() where id=p_order_id;
  else
    update public.orders set fulfillment_method='PICKUP',shipping_address_snapshot=null,
      shipping_minor=0,shipping_quote_minor=0,shipping_quote_status='NOT_REQUIRED',
      shipping_quote_note=null,shipping_quoted_at=null,shipping_quote_accepted_at=null,
      updated_at=clock_timestamp() where id=p_order_id;
  end if;
  return jsonb_build_object('success',true,'fulfillment_method',upper(p_method));
end;
$$;

create or replace function public.seller_submit_shipping_quote(
  p_order_id uuid, p_shipping_minor bigint, p_note text default null
) returns jsonb
language plpgsql security definer set search_path=public
as $$
declare v_user uuid:=auth.uid(); v_order public.orders%rowtype;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if p_shipping_minor is null or p_shipping_minor < 0 or p_shipping_minor > 100000000 then
    raise exception 'Enter a valid shipping amount';
  end if;
  select * into v_order from public.orders where id=p_order_id for update;
  if not found then raise exception 'Order not found'; end if;
  if v_order.seller_id<>v_user then raise exception 'Only the seller can quote shipping'; end if;
  if v_order.status<>'PENDING_PAYMENT' or v_order.fulfillment_method<>'SHIP' then
    raise exception 'This order is not awaiting a shipping quote';
  end if;
  if v_order.shipping_quote_status not in ('REQUESTED','QUOTED') then
    raise exception 'Shipping quote can no longer be changed';
  end if;
  if v_order.payment_due_at is not null and v_order.payment_due_at<=clock_timestamp() then
    raise exception 'The payment deadline has passed';
  end if;
  update public.orders set shipping_quote_minor=p_shipping_minor,
    shipping_quote_status='QUOTED',
    shipping_quote_note=nullif(left(btrim(coalesce(p_note,'')),500),''),
    shipping_quoted_at=clock_timestamp(),shipping_quote_accepted_at=null,
    shipping_minor=0,updated_at=clock_timestamp()
  where id=p_order_id;
  return jsonb_build_object('success',true,'shipping_quote_status','QUOTED');
end;
$$;

create or replace function public.buyer_accept_shipping_quote(p_order_id uuid)
returns jsonb language plpgsql security definer set search_path=public
as $$
declare
  v_user uuid:=auth.uid();
  v_order public.orders%rowtype;
  v_settings public.platform_settings%rowtype;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  select * into v_settings from public.platform_settings where id=true;
  select * into v_order from public.orders where id=p_order_id for update;
  if not found then raise exception 'Order not found'; end if;
  if v_order.buyer_id<>v_user then raise exception 'Only the buyer can accept this quote'; end if;
  if v_order.status<>'PENDING_PAYMENT' or v_order.fulfillment_method<>'SHIP'
     or v_order.shipping_quote_status<>'QUOTED' or v_order.shipping_quote_minor is null then
    raise exception 'There is no shipping quote to accept';
  end if;
  if v_order.payment_due_at is not null and v_order.payment_due_at<=clock_timestamp() then
    raise exception 'The payment deadline has passed';
  end if;
  update public.orders set shipping_minor=shipping_quote_minor,
    shipping_quote_status='ACCEPTED',shipping_quote_accepted_at=clock_timestamp(),
    payment_due_at=clock_timestamp()+make_interval(hours => v_settings.winner_payment_hours),
    updated_at=clock_timestamp() where id=p_order_id;
  return jsonb_build_object('success',true,'shipping_minor',v_order.shipping_quote_minor);
end;
$$;

revoke all on function public.seller_submit_shipping_quote(uuid,bigint,text) from public,anon;
revoke all on function public.buyer_accept_shipping_quote(uuid) from public,anon;
grant execute on function public.seller_submit_shipping_quote(uuid,bigint,text) to authenticated;
grant execute on function public.buyer_accept_shipping_quote(uuid) to authenticated;
