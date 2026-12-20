-- Manual order fulfillment with seller-entered courier details and pickup support.
alter table public.orders
  add column if not exists fulfillment_method text,
  add column if not exists shipping_address_snapshot jsonb;

alter table public.orders
  drop constraint if exists orders_fulfillment_method_check;
alter table public.orders
  add constraint orders_fulfillment_method_check
  check (fulfillment_method is null or fulfillment_method in ('SHIP', 'PICKUP'));

alter table public.shipments
  add column if not exists seller_note text;

create unique index if not exists shipments_one_per_order_idx
  on public.shipments(order_id);

-- Shipment details are readable by order participants but can only be changed
-- through the authenticated, ownership-checked RPCs below.
revoke all on table public.shipments from anon, authenticated;
grant select on table public.shipments to authenticated;

create or replace function public.buyer_set_order_fulfillment(
  p_order_id uuid,
  p_method text,
  p_address jsonb default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user uuid := auth.uid();
  v_order public.orders%rowtype;
  v_address jsonb;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if upper(coalesce(p_method, '')) not in ('SHIP', 'PICKUP') then
    raise exception 'Choose shipping or pickup';
  end if;

  select * into v_order from public.orders where id = p_order_id for update;
  if not found then raise exception 'Order not found'; end if;
  if v_order.buyer_id <> v_user then raise exception 'Only the buyer can choose fulfillment'; end if;
  if v_order.status <> 'PAID' then raise exception 'Fulfillment can be selected after payment'; end if;
  if exists (select 1 from public.shipments where order_id = p_order_id) then
    raise exception 'Fulfillment has already started';
  end if;

  if upper(p_method) = 'SHIP' then
    if p_address is null or jsonb_typeof(p_address) is distinct from 'object'
       or nullif(btrim(p_address->>'recipient_name'), '') is null
       or nullif(btrim(p_address->>'phone'), '') is null
       or nullif(btrim(p_address->>'address_line_1'), '') is null
       or nullif(btrim(p_address->>'city'), '') is null
       or nullif(btrim(p_address->>'province'), '') is null then
      raise exception 'Complete the recipient, phone, street, city, and province fields';
    end if;
    v_address := jsonb_build_object(
      'recipient_name', left(btrim(p_address->>'recipient_name'), 120),
      'phone', left(btrim(p_address->>'phone'), 40),
      'address_line_1', left(btrim(p_address->>'address_line_1'), 240),
      'address_line_2', left(btrim(coalesce(p_address->>'address_line_2', '')), 240),
      'barangay', left(btrim(coalesce(p_address->>'barangay', '')), 120),
      'city', left(btrim(p_address->>'city'), 120),
      'province', left(btrim(p_address->>'province'), 120),
      'postal_code', left(btrim(coalesce(p_address->>'postal_code', '')), 20),
      'country', 'PH'
    );
  else
    v_address := null;
  end if;

  update public.orders
  set fulfillment_method = upper(p_method),
      shipping_address_snapshot = v_address,
      updated_at = clock_timestamp()
  where id = p_order_id;

  return jsonb_build_object('success', true, 'fulfillment_method', upper(p_method));
end;
$$;

create or replace function public.seller_start_order_fulfillment(
  p_order_id uuid,
  p_carrier text default null,
  p_tracking_number text default null,
  p_tracking_url text default null,
  p_seller_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user uuid := auth.uid();
  v_order public.orders%rowtype;
  v_carrier text;
  v_tracking text;
  v_url text;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  select * into v_order from public.orders where id = p_order_id for update;
  if not found then raise exception 'Order not found'; end if;
  if v_order.seller_id <> v_user then raise exception 'Only the seller can prepare this order'; end if;
  if v_order.status not in ('PAID', 'PREPARING') then
    raise exception 'This order is not ready for fulfillment';
  end if;
  if v_order.fulfillment_method is null then
    raise exception 'The buyer must choose shipping or pickup first';
  end if;

  if v_order.fulfillment_method = 'SHIP' then
    v_carrier := nullif(left(btrim(coalesce(p_carrier, '')), 100), '');
    if v_carrier is null then raise exception 'Enter the courier or delivery provider'; end if;
    v_tracking := nullif(left(btrim(coalesce(p_tracking_number, '')), 120), '');
    v_url := nullif(left(btrim(coalesce(p_tracking_url, '')), 1000), '');
    if v_url is not null and v_url !~* '^https://[^[:space:]]+$' then
      raise exception 'Tracking URL must use HTTPS';
    end if;
  else
    v_carrier := 'PICKUP';
    v_tracking := null;
    v_url := null;
  end if;

  insert into public.shipments(
    order_id, carrier, tracking_number, tracking_url, status, shipping_fee_minor, seller_note
  ) values (
    p_order_id, v_carrier, v_tracking, v_url, 'PREPARING', v_order.shipping_minor,
    nullif(left(btrim(coalesce(p_seller_note, '')), 1000), '')
  )
  on conflict (order_id) do update
  set carrier = excluded.carrier,
      tracking_number = excluded.tracking_number,
      tracking_url = excluded.tracking_url,
      seller_note = excluded.seller_note,
      updated_at = clock_timestamp()
  where shipments.status = 'PREPARING';

  if not found then raise exception 'Shipment has already been dispatched'; end if;

  update public.orders
  set status = 'PREPARING', updated_at = clock_timestamp()
  where id = p_order_id and status = 'PAID';

  return jsonb_build_object('success', true, 'status', 'PREPARING');
end;
$$;

create or replace function public.seller_mark_order_shipped(p_order_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user uuid := auth.uid();
  v_order public.orders%rowtype;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  select * into v_order from public.orders where id = p_order_id for update;
  if not found then raise exception 'Order not found'; end if;
  if v_order.seller_id <> v_user then raise exception 'Only the seller can dispatch this order'; end if;
  if v_order.status <> 'PREPARING' then raise exception 'Order is not being prepared'; end if;

  update public.shipments
  set status = 'SHIPPED', shipped_at = clock_timestamp(), updated_at = clock_timestamp()
  where order_id = p_order_id and status = 'PREPARING';
  if not found then raise exception 'Shipment details are missing'; end if;

  update public.orders
  set status = 'SHIPPED', updated_at = clock_timestamp()
  where id = p_order_id;

  return jsonb_build_object('success', true, 'status', 'SHIPPED');
end;
$$;

create or replace function public.buyer_confirm_order_received(p_order_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user uuid := auth.uid();
  v_order public.orders%rowtype;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  select * into v_order from public.orders where id = p_order_id for update;
  if not found then raise exception 'Order not found'; end if;
  if v_order.buyer_id <> v_user then raise exception 'Only the buyer can confirm receipt'; end if;
  if v_order.status <> 'SHIPPED' then raise exception 'Order is not awaiting delivery confirmation'; end if;

  update public.shipments
  set status = 'DELIVERED', delivered_at = clock_timestamp(), updated_at = clock_timestamp()
  where order_id = p_order_id and status in ('SHIPPED', 'IN_TRANSIT');
  if not found then raise exception 'Shipment is not ready for delivery confirmation'; end if;

  update public.orders
  set status = 'DELIVERED', updated_at = clock_timestamp()
  where id = p_order_id;

  return jsonb_build_object('success', true, 'status', 'DELIVERED');
end;
$$;

create or replace function public.seller_complete_order(p_order_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user uuid := auth.uid();
  v_order public.orders%rowtype;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  select * into v_order from public.orders where id = p_order_id for update;
  if not found then raise exception 'Order not found'; end if;
  if v_order.seller_id <> v_user then raise exception 'Only the seller can complete this order'; end if;
  if v_order.status <> 'DELIVERED' then raise exception 'Buyer must confirm receipt first'; end if;

  update public.orders
  set status = 'COMPLETED', updated_at = clock_timestamp()
  where id = p_order_id;

  return jsonb_build_object('success', true, 'status', 'COMPLETED');
end;
$$;

revoke all on function public.buyer_set_order_fulfillment(uuid,text,jsonb) from public, anon;
revoke all on function public.seller_start_order_fulfillment(uuid,text,text,text,text) from public, anon;
revoke all on function public.seller_mark_order_shipped(uuid) from public, anon;
revoke all on function public.buyer_confirm_order_received(uuid) from public, anon;
revoke all on function public.seller_complete_order(uuid) from public, anon;

grant execute on function public.buyer_set_order_fulfillment(uuid,text,jsonb) to authenticated;
grant execute on function public.seller_start_order_fulfillment(uuid,text,text,text,text) to authenticated;
grant execute on function public.seller_mark_order_shipped(uuid) to authenticated;
grant execute on function public.buyer_confirm_order_received(uuid) to authenticated;
grant execute on function public.seller_complete_order(uuid) to authenticated;
