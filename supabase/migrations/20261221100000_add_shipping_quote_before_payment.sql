-- Collect fulfillment details and finalize shipping price before checkout.
alter table public.orders
  add column if not exists shipping_quote_minor bigint,
  add column if not exists shipping_quote_due_at timestamptz,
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
  v_settings public.platform_settings%rowtype;
  v_address jsonb;
  v_payment_due_at timestamptz;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  select * into v_settings from public.platform_settings where id=true;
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
  if v_order.shipping_quote_due_at is not null and v_order.shipping_quote_due_at <= clock_timestamp()
     and v_order.shipping_quote_status in ('REQUESTED','QUOTED') then
    raise exception 'The shipping quote deadline has passed';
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
      shipping_quote_due_at=clock_timestamp()+make_interval(hours => v_settings.winner_payment_hours),
      payment_due_at=null,updated_at=clock_timestamp() where id=p_order_id;
    update public.inventory_reservations
    set expires_at=(select shipping_quote_due_at from public.orders where id=p_order_id)
    where order_id=p_order_id and status='ACTIVE';
  else
    v_payment_due_at := coalesce(
      v_order.payment_due_at,
      clock_timestamp()+make_interval(hours => v_settings.winner_payment_hours)
    );
    update public.orders set fulfillment_method='PICKUP',shipping_address_snapshot=null,
      shipping_minor=0,shipping_quote_minor=0,shipping_quote_status='NOT_REQUIRED',
      shipping_quote_note=null,shipping_quoted_at=null,shipping_quote_accepted_at=null,
      shipping_quote_due_at=null,payment_due_at=v_payment_due_at,updated_at=clock_timestamp() where id=p_order_id;
    update public.inventory_reservations set expires_at=v_payment_due_at
      where order_id=p_order_id and status='ACTIVE';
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
  if v_order.shipping_quote_due_at is null or v_order.shipping_quote_due_at<=clock_timestamp() then
    raise exception 'The shipping quote deadline has passed';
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
  if v_order.shipping_quote_due_at is null or v_order.shipping_quote_due_at<=clock_timestamp() then
    raise exception 'The shipping quote deadline has passed';
  end if;
  update public.orders set shipping_minor=shipping_quote_minor,
    shipping_quote_status='ACCEPTED',shipping_quote_accepted_at=clock_timestamp(),
    shipping_quote_due_at=null,
    payment_due_at=clock_timestamp()+make_interval(hours => v_settings.winner_payment_hours),
    updated_at=clock_timestamp() where id=p_order_id;
  update public.inventory_reservations
  set expires_at=(select payment_due_at from public.orders where id=p_order_id)
  where order_id=p_order_id and status='ACTIVE';
  return jsonb_build_object('success',true,'shipping_minor',v_order.shipping_quote_minor);
end;
$$;

revoke all on function public.seller_submit_shipping_quote(uuid,bigint,text) from public,anon;
revoke all on function public.buyer_accept_shipping_quote(uuid) from public,anon;
grant execute on function public.seller_submit_shipping_quote(uuid,bigint,text) to authenticated;
grant execute on function public.buyer_accept_shipping_quote(uuid) to authenticated;


-- A seller must not resolve an auction while the shipping quote is pending.
CREATE OR REPLACE FUNCTION public.select_nonpayment_resolution(p_auction_id uuid, p_resolution text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_settings public.platform_settings%rowtype;
  v_a public.auctions%rowtype;
  v_l public.listings%rowtype;
  v_order public.orders%rowtype;
  v_bidder uuid;
  v_amount bigint;
  v_resolution_id uuid;
  v_existing public.auction_resolutions%rowtype;
  v_successor uuid;
  v_new_listing_id uuid;
  v_new_auction_id uuid;
  v_new_slug text;
  v_now timestamptz := clock_timestamp();
  v_duration interval;
begin
  select * into v_settings
  from public.platform_settings
  limit 1;

  if not found then
    raise exception 'Platform settings are not configured';
  end if;

  if v_user is null then
    raise exception 'Authentication required';
  end if;

  if not exists (
    select 1 from public.profiles
    where id = v_user and account_status = 'ACTIVE'
  ) then
    raise exception 'Your account is not eligible to manage marketplace transactions';
  end if;

  if p_resolution is null or p_resolution not in ('OFFER_TO_NEXT_BIDDER', 'RELIST', 'END_WITHOUT_SALE') then
    raise exception 'Invalid resolution';
  end if;

  select * into v_a
  from public.auctions
  where id = p_auction_id
  for update;

  if not found then
    raise exception 'Auction not found';
  end if;

  select * into v_l
  from public.listings
  where id = v_a.listing_id
  for update;

  if v_l.seller_id <> v_user then
    raise exception 'Only the seller can choose this resolution';
  end if;

  if v_a.status not in ('AWAITING_PAYMENT', 'RESOLUTION_REQUIRED') then
    raise exception 'Auction is not awaiting a non-payment resolution';
  end if;

  if v_a.status = 'AWAITING_PAYMENT' then
    select * into v_order
    from public.orders
    where auction_id = p_auction_id
      and status in ('PENDING_PAYMENT','PAYMENT_EXPIRED')
    for update;

    if not found then
      raise exception 'Winner payment deadline has not passed';
    end if;
    if v_order.status = 'PENDING_PAYMENT' then
      if v_order.payment_due_at is null or v_order.payment_due_at > v_now then
        raise exception 'Winner payment deadline has not passed';
      end if;
      update public.orders
      set status = 'PAYMENT_EXPIRED', updated_at = v_now
      where id = v_order.id;
    end if;
  end if;

  select * into v_existing
  from public.auction_resolutions
  where auction_id = p_auction_id and status = 'OPEN'
  order by created_at desc
  limit 1;

  if found then
    if v_existing.resolution <> p_resolution then
      if exists (
        select 1 from public.successor_offers
        where auction_id = p_auction_id
          and status = 'PENDING'
          and response_deadline > v_now
      ) then
        raise exception 'A successor invitation is still pending';
      end if;

      update public.auction_resolutions
      set status = 'COMPLETED'
      where id = v_existing.id;

      insert into public.auction_resolutions(auction_id, seller_id, resolution)
      values (p_auction_id, v_user, p_resolution)
      returning id into v_resolution_id;
    else
      v_resolution_id := v_existing.id;
    end if;
  else
    insert into public.auction_resolutions(auction_id, seller_id, resolution)
    values (p_auction_id, v_user, p_resolution)
    returning id into v_resolution_id;
  end if;

  if p_resolution = 'OFFER_TO_NEXT_BIDDER' then
    update public.successor_offers
    set status = 'EXPIRED'
    where auction_id = p_auction_id
      and status = 'PENDING'
      and response_deadline <= v_now;

    if exists (
      select 1 from public.successor_offers
      where auction_id = p_auction_id and status = 'PENDING'
    ) then
      raise exception 'A successor invitation is already pending';
    end if;

    select b.bidder_id, b.amount_minor
    into v_bidder, v_amount
    from public.bids b
    join public.profiles p
      on p.id = b.bidder_id and p.account_status = 'ACTIVE'
    where b.auction_id = p_auction_id
      and b.bidder_id <> v_a.winner_id
      and not exists (
        select 1
        from public.successor_offers so
        where so.auction_id = p_auction_id
          and so.bidder_id = b.bidder_id
          and so.status in ('DECLINED', 'EXPIRED', 'ACCEPTED')
      )
    order by b.amount_minor desc, b.accepted_at asc
    limit 1;

    if v_bidder is null then
      raise exception 'There is no eligible next bidder. Choose another resolution.';
    end if;

    insert into public.successor_offers(
      auction_id, resolution_id, bidder_id, amount_minor, response_deadline
    )
    values (
      p_auction_id,
      v_resolution_id,
      v_bidder,
      v_amount,
      v_now + make_interval(hours => v_settings.successor_response_hours)
    )
    returning id into v_successor;

    update public.auctions
    set status = 'RESOLUTION_REQUIRED', updated_at = v_now
    where id = p_auction_id;

  elsif p_resolution = 'RELIST' then
    -- Preserve the ended auction and its bid history. Relisting creates a
    -- fresh listing/auction pair with a clean bid ledger and the same terms.
    v_duration := v_a.ends_at - v_a.starts_at;
    if v_duration <= interval '0' then
      v_duration := interval '1 day';
    end if;

    v_new_listing_id := gen_random_uuid();
    v_new_slug := left(v_l.slug, 110) || '-relist-' || substr(gen_random_uuid()::text, 1, 8);

    insert into public.listings(
      id, seller_id, category_id, listing_type, status,
      title, slug, description, condition, quantity,
      location_city, location_region, shipping_details,
      fixed_price_minor, offer_enabled, published_at
    )
    values (
      v_new_listing_id, v_l.seller_id, v_l.category_id, v_l.listing_type, 'ACTIVE',
      v_l.title, v_new_slug, v_l.description, v_l.condition, greatest(v_l.quantity, 1),
      v_l.location_city, v_l.location_region, v_l.shipping_details,
      v_l.fixed_price_minor, v_l.offer_enabled, v_now
    );

    insert into public.listing_images(listing_id, storage_path, alt_text, sort_order)
    select v_new_listing_id, storage_path, alt_text, sort_order
    from public.listing_images
    where listing_id = v_l.id
    order by sort_order, created_at;

    insert into public.auctions(
      listing_id, status, starting_price_minor, current_price_minor,
      min_increment_minor, reserve_price_minor, buy_now_price_minor,
      buy_now_policy, starts_at, ends_at
    )
    values (
      v_new_listing_id, 'ACTIVE', v_a.starting_price_minor, v_a.starting_price_minor,
      v_a.min_increment_minor, v_a.reserve_price_minor, v_a.buy_now_price_minor,
      v_a.buy_now_policy, v_now, v_now + v_duration
    )
    returning id into v_new_auction_id;

    update public.auction_resolutions
    set status = 'COMPLETED'
    where id = v_resolution_id;

    update public.auctions
    set status = 'NO_SALE', updated_at = v_now, version = version + 1
    where id = p_auction_id;

    update public.listings
    set status = 'UNSOLD', updated_at = v_now
    where id = v_l.id;

  else
    update public.auction_resolutions
    set status = 'COMPLETED'
    where id = v_resolution_id;

    update public.auctions
    set status = 'NO_SALE', updated_at = v_now, version = version + 1
    where id = p_auction_id;

    update public.listings
    set status = 'UNSOLD', updated_at = v_now
    where id = v_l.id;
  end if;

  insert into public.auction_events(auction_id, actor_id, event_type, metadata)
  values (
    p_auction_id,
    v_user,
    'NONPAYMENT_RESOLUTION_SELECTED',
    jsonb_build_object(
      'resolution', p_resolution,
      'successor_offer_id', v_successor,
      'relisted_listing_id', v_new_listing_id,
      'relisted_auction_id', v_new_auction_id
    )
  );

  return jsonb_build_object(
    'success', true,
    'resolution', p_resolution,
    'successorOfferId', v_successor,
    'newListingId', v_new_listing_id,
    'newAuctionId', v_new_auction_id
  );
end;
$function$

