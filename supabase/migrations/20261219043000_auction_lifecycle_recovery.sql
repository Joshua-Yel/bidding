-- Auction lifecycle recovery and transaction eligibility hardening.
-- Safe to apply after the initial schema and seller workspace migrations.

create or replace function public.activate_due_auctions()
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_count integer;
  v_now timestamptz := clock_timestamp();
begin
  if auth.role() <> 'service_role' then
    raise exception 'Service role required';
  end if;

  -- Activate every due scheduled auction, including auctions whose end time
  -- passed while the worker was unavailable. The worker's settlement pass
  -- runs immediately after this function and will close overdue auctions.
  update public.auctions a
  set status = 'ACTIVE',
      updated_at = v_now,
      version = version + 1
  from public.listings l
  where a.listing_id = l.id
    and a.status = 'SCHEDULED'
    and l.status = 'SCHEDULED'
    and a.starts_at <= v_now;

  get diagnostics v_count = row_count;

  update public.listings l
  set status = 'ACTIVE',
      updated_at = v_now
  from public.auctions a
  where a.listing_id = l.id
    and a.status = 'ACTIVE'
    and l.status = 'SCHEDULED';

  return v_count;
end;
$$;

revoke all on function public.activate_due_auctions() from public;
grant execute on function public.activate_due_auctions() to service_role;


create or replace function public.select_nonpayment_resolution(
  p_auction_id uuid,
  p_resolution text
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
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
      and status = 'PENDING_PAYMENT'
    for update;

    if not found or v_order.payment_due_at > v_now then
      raise exception 'Winner payment deadline has not passed';
    end if;

    update public.orders
    set status = 'PAYMENT_EXPIRED', updated_at = v_now
    where id = v_order.id;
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
$$;

revoke all on function public.select_nonpayment_resolution(uuid, text) from public;
grant execute on function public.select_nonpayment_resolution(uuid, text) to authenticated;


-- Ensure every buyer-facing transaction entry point rejects restricted and
-- suspended accounts, not just bid submission.
create or replace function public.buy_now(p_auction_id uuid, p_idempotency_key uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user uuid := auth.uid();
  v_a public.auctions%rowtype;
  v_l public.listings%rowtype;
  v_now timestamptz;
  v_settings public.platform_settings%rowtype;
  v_order uuid;
  v_cached jsonb;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if not exists (select 1 from public.profiles where id = v_user and account_status = 'ACTIVE') then
    raise exception 'Your account is not eligible to buy';
  end if;
  if p_idempotency_key is null then raise exception 'Idempotency key required'; end if;

  select result into v_cached
  from public.idempotency_records
  where user_id = v_user and idempotency_key = p_idempotency_key and operation = 'BUY_NOW';
  if v_cached is not null then return v_cached; end if;

  select * into v_a from public.auctions where id = p_auction_id for update;
  if not found then raise exception 'Auction not found'; end if;
  v_now := clock_timestamp();
  select * into v_settings from public.platform_settings where id = true;
  select * into v_l from public.listings where id = v_a.listing_id;

  if v_l.seller_id = v_user then raise exception 'You cannot buy your own listing'; end if;
  if v_a.status <> 'ACTIVE' or v_now >= v_a.ends_at then raise exception 'Buy Now is no longer available'; end if;
  if v_a.buy_now_price_minor is null or v_a.buy_now_policy is null then raise exception 'Buy Now is not enabled'; end if;
  if v_a.buy_now_price_minor <= v_a.current_price_minor then raise exception 'Buy Now price must be higher than the current bid'; end if;
  if v_a.buy_now_policy = 'UNTIL_FIRST_BID' and v_a.bid_count > 0 then raise exception 'Buy Now ended after the first bid'; end if;
  if v_a.buy_now_policy = 'UNTIL_RESERVE_MET' and v_a.reserve_met_at is not null then raise exception 'Buy Now ended because the reserve was met'; end if;

  insert into public.orders(listing_id, auction_id, buyer_id, seller_id, item_subtotal_minor, payment_due_at)
  values (v_l.id, v_a.id, v_user, v_l.seller_id, v_a.buy_now_price_minor, v_now + make_interval(hours => v_settings.winner_payment_hours))
  returning id into v_order;

  update public.auctions set status = 'AWAITING_PAYMENT', winner_id = v_user, version = version + 1, updated_at = v_now where id = v_a.id;
  update public.listings set status = 'SOLD', updated_at = v_now where id = v_l.id;
  insert into public.auction_events(auction_id, actor_id, event_type, metadata, idempotency_key)
  values (v_a.id, v_user, 'BUY_NOW_COMPLETED', jsonb_build_object('order_id', v_order), p_idempotency_key);

  v_cached := jsonb_build_object('success', true, 'orderId', v_order);
  insert into public.idempotency_records(user_id, idempotency_key, operation, result)
  values (v_user, p_idempotency_key, 'BUY_NOW', v_cached);
  return v_cached;
end;
$$;
revoke all on function public.buy_now(uuid, uuid) from public;
grant execute on function public.buy_now(uuid, uuid) to authenticated;


create or replace function public.purchase_fixed_price_listing(
  p_listing_id uuid, p_quantity int, p_idempotency_key uuid
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user uuid := auth.uid();
  v_settings public.platform_settings%rowtype;
  v_listing public.listings%rowtype;
  v_order uuid;
  v_cached jsonb;
  v_total bigint;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if not exists (select 1 from public.profiles where id = v_user and account_status = 'ACTIVE') then
    raise exception 'Your account is not eligible to purchase';
  end if;
  if p_quantity is null or p_quantity < 1 or p_idempotency_key is null then
    raise exception 'Invalid purchase request';
  end if;

  select * into v_settings from public.platform_settings where id = true;
  select result into v_cached
  from public.idempotency_records
  where user_id = v_user and idempotency_key = p_idempotency_key and operation = 'FIXED_PURCHASE';
  if v_cached is not null then return v_cached; end if;

  select * into v_listing from public.listings where id = p_listing_id for update;
  if not found or v_listing.status <> 'ACTIVE' or v_listing.listing_type <> 'FIXED_PRICE' then
    raise exception 'Listing is not available for purchase';
  end if;
  if v_listing.seller_id = v_user then raise exception 'You cannot purchase your own listing'; end if;
  if v_listing.quantity < p_quantity then raise exception 'Not enough quantity is available'; end if;

  v_total := v_listing.fixed_price_minor * p_quantity;
  insert into public.orders(listing_id, buyer_id, seller_id, item_subtotal_minor, payment_due_at)
  values (v_listing.id, v_user, v_listing.seller_id, v_total, clock_timestamp() + make_interval(hours => v_settings.winner_payment_hours))
  returning id into v_order;

  update public.listings
  set quantity = quantity - p_quantity,
      status = case when quantity - p_quantity = 0 then 'SOLD'::public.listing_status else status end,
      updated_at = clock_timestamp()
  where id = v_listing.id;

  insert into public.inventory_reservations(listing_id, buyer_id, order_id, quantity, expires_at)
  select v_listing.id, v_user, v_order, p_quantity, payment_due_at
  from public.orders where id = v_order;

  v_cached := jsonb_build_object('success', true, 'orderId', v_order, 'totalMinor', v_total);
  insert into public.idempotency_records(user_id, idempotency_key, operation, result)
  values (v_user, p_idempotency_key, 'FIXED_PURCHASE', v_cached);
  return v_cached;
end;
$$;
revoke all on function public.purchase_fixed_price_listing(uuid, int, uuid) from public;
grant execute on function public.purchase_fixed_price_listing(uuid, int, uuid) to authenticated;


create or replace function public.submit_offer(
  p_listing_id uuid, p_amount_minor bigint, p_idempotency_key uuid
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user uuid := auth.uid();
  v_settings public.platform_settings%rowtype;
  v_listing public.listings%rowtype;
  v_offer uuid;
  v_cached jsonb;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if not exists (select 1 from public.profiles where id = v_user and account_status = 'ACTIVE') then
    raise exception 'Your account is not eligible to make offers';
  end if;
  if p_amount_minor is null or p_amount_minor <= 0 or p_idempotency_key is null then
    raise exception 'Invalid offer';
  end if;

  select * into v_settings from public.platform_settings where id = true;
  select result into v_cached
  from public.idempotency_records
  where user_id = v_user and idempotency_key = p_idempotency_key and operation = 'SUBMIT_OFFER';
  if v_cached is not null then return v_cached; end if;

  select * into v_listing from public.listings where id = p_listing_id for update;
  if not found or v_listing.status <> 'ACTIVE' or v_listing.listing_type <> 'FIXED_PRICE' or not v_listing.offer_enabled then
    raise exception 'Offers are not available for this listing';
  end if;
  if v_listing.seller_id = v_user then raise exception 'You cannot make an offer on your own listing'; end if;
  if p_amount_minor >= v_listing.fixed_price_minor then raise exception 'Offer must be lower than the asking price'; end if;

  insert into public.offers(listing_id, buyer_id, seller_id, amount_minor, status, expires_at)
  values (v_listing.id, v_user, v_listing.seller_id, p_amount_minor, 'PENDING', clock_timestamp() + make_interval(hours => v_settings.offer_expiry_hours))
  returning id into v_offer;

  insert into public.offer_events(offer_id, actor_id, action, amount_minor)
  values (v_offer, v_user, 'SUBMITTED', p_amount_minor);

  v_cached := jsonb_build_object('success', true, 'offerId', v_offer);
  insert into public.idempotency_records(user_id, idempotency_key, operation, result)
  values (v_user, p_idempotency_key, 'SUBMIT_OFFER', v_cached);
  return v_cached;
end;
$$;
revoke all on function public.submit_offer(uuid, bigint, uuid) from public;
grant execute on function public.submit_offer(uuid, bigint, uuid) to authenticated;


create or replace function public.respond_to_offer(
  p_offer_id uuid, p_action text, p_counter_amount_minor bigint default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user uuid := auth.uid();
  v_settings public.platform_settings%rowtype;
  v_offer public.offers%rowtype;
  v_listing public.listings%rowtype;
  v_order uuid;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if not exists (select 1 from public.profiles where id = v_user and account_status = 'ACTIVE') then
    raise exception 'Your account is not eligible to respond to offers';
  end if;

  select * into v_settings from public.platform_settings where id = true;
  select * into v_offer from public.offers where id = p_offer_id for update;
  if not found or v_offer.status not in ('PENDING', 'COUNTERED') or v_offer.expires_at <= clock_timestamp() then
    raise exception 'Offer is no longer active';
  end if;

  select * into v_listing from public.listings where id = v_offer.listing_id for update;

  if p_action = 'DECLINE' and v_user = v_offer.seller_id then
    update public.offers set status = 'DECLINED' where id = p_offer_id;
    insert into public.offer_events(offer_id, actor_id, action, amount_minor)
    values (p_offer_id, v_user, 'DECLINED', v_offer.amount_minor);
    return jsonb_build_object('success', true, 'status', 'DECLINED');

  elsif p_action = 'COUNTER' and v_user = v_offer.seller_id then
    if p_counter_amount_minor is null or p_counter_amount_minor <= v_offer.amount_minor or p_counter_amount_minor >= v_listing.fixed_price_minor then
      raise exception 'Enter a valid counteroffer amount';
    end if;
    update public.offers
    set status = 'COUNTERED',
        amount_minor = p_counter_amount_minor,
        expires_at = clock_timestamp() + make_interval(hours => v_settings.offer_expiry_hours)
    where id = p_offer_id;
    insert into public.offer_events(offer_id, actor_id, action, amount_minor)
    values (p_offer_id, v_user, 'COUNTERED', p_counter_amount_minor);
    return jsonb_build_object('success', true, 'status', 'COUNTERED');

  elsif p_action = 'WITHDRAW_COUNTER' and v_user = v_offer.buyer_id and v_offer.status = 'COUNTERED' then
    update public.offers set status = 'WITHDRAWN' where id = p_offer_id;
    insert into public.offer_events(offer_id, actor_id, action, amount_minor)
    values (p_offer_id, v_user, 'WITHDRAWN', v_offer.amount_minor);
    return jsonb_build_object('success', true, 'status', 'WITHDRAWN');

  elsif (
    (p_action = 'ACCEPT' and v_user = v_offer.seller_id and v_offer.status = 'PENDING')
    or (p_action = 'ACCEPT_COUNTER' and v_user = v_offer.buyer_id and v_offer.status = 'COUNTERED')
  ) then
    if not exists (
      select 1 from public.profiles
      where id = v_offer.buyer_id and account_status = 'ACTIVE'
    ) or not exists (
      select 1 from public.profiles
      where id = v_offer.seller_id and account_status = 'ACTIVE'
    ) then
      raise exception 'Both parties must have active accounts to convert an offer into an order';
    end if;
    if v_listing.status <> 'ACTIVE' or v_listing.quantity < 1 then
      raise exception 'Item is no longer available';
    end if;

    insert into public.orders(listing_id, buyer_id, seller_id, item_subtotal_minor, payment_due_at)
    values (v_listing.id, v_offer.buyer_id, v_offer.seller_id, v_offer.amount_minor, clock_timestamp() + make_interval(hours => v_settings.winner_payment_hours))
    returning id into v_order;

    update public.listings
    set quantity = quantity - 1,
        status = case when quantity = 1 then 'SOLD'::public.listing_status else status end,
        updated_at = clock_timestamp()
    where id = v_listing.id;

    insert into public.inventory_reservations(listing_id, buyer_id, order_id, quantity, expires_at)
    select v_listing.id, v_offer.buyer_id, v_order, 1, payment_due_at
    from public.orders where id = v_order;

    update public.offers set status = 'CONVERTED_TO_ORDER', order_id = v_order where id = p_offer_id;
    insert into public.offer_events(offer_id, actor_id, action, amount_minor)
    values (p_offer_id, v_user, 'ACCEPTED', v_offer.amount_minor);
    return jsonb_build_object('success', true, 'status', 'CONVERTED_TO_ORDER', 'orderId', v_order);
  end if;

  raise exception 'You are not allowed to perform that offer action';
end;
$$;
revoke all on function public.respond_to_offer(uuid, text, bigint) from public;
grant execute on function public.respond_to_offer(uuid, text, bigint) to authenticated;


create or replace function public.respond_to_successor_offer(
  p_successor_offer_id uuid, p_accept boolean
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user uuid := auth.uid();
  v_settings public.platform_settings%rowtype;
  v_offer public.successor_offers%rowtype;
  v_a public.auctions%rowtype;
  v_l public.listings%rowtype;
  v_order uuid;
  v_now timestamptz := clock_timestamp();
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if not exists (select 1 from public.profiles where id = v_user and account_status = 'ACTIVE') then
    raise exception 'Your account is not eligible to accept auction invitations';
  end if;

  select * into v_settings from public.platform_settings where id = true;
  select * into v_offer from public.successor_offers where id = p_successor_offer_id for update;
  if not found or v_offer.bidder_id <> v_user or v_offer.status <> 'PENDING' then
    raise exception 'Successor offer is not available';
  end if;

  select * into v_a from public.auctions where id = v_offer.auction_id for update;
  if v_offer.response_deadline <= v_now then
    update public.successor_offers set status = 'EXPIRED' where id = p_successor_offer_id;
    update public.auction_resolutions set status = 'OPEN' where id = v_offer.resolution_id;
    return jsonb_build_object('success', false, 'status', 'EXPIRED');
  end if;

  if not p_accept then
    update public.successor_offers set status = 'DECLINED' where id = p_successor_offer_id;
    update public.auction_resolutions set status = 'OPEN' where id = v_offer.resolution_id;
    update public.auctions set status = 'RESOLUTION_REQUIRED' where id = v_a.id;
    return jsonb_build_object('success', true, 'status', 'DECLINED');
  end if;

  select * into v_l from public.listings where id = v_a.listing_id for update;
  if not exists (select 1 from public.profiles where id = v_l.seller_id and account_status = 'ACTIVE') then
    raise exception 'The seller account is not eligible to receive orders';
  end if;
  if v_a.status <> 'RESOLUTION_REQUIRED' then
    raise exception 'Auction resolution is no longer active';
  end if;

  insert into public.orders(listing_id, auction_id, buyer_id, seller_id, item_subtotal_minor, payment_due_at)
  values (v_l.id, v_a.id, v_user, v_l.seller_id, v_offer.amount_minor, v_now + make_interval(hours => v_settings.winner_payment_hours))
  returning id into v_order;

  update public.successor_offers set status = 'ACCEPTED' where id = p_successor_offer_id;
  update public.auction_resolutions set status = 'COMPLETED' where id = v_offer.resolution_id;
  update public.auctions set status = 'AWAITING_PAYMENT', winner_id = v_user, updated_at = v_now, version = version + 1 where id = v_a.id;
  update public.listings set status = 'ENDED', updated_at = v_now where id = v_l.id;

  insert into public.auction_events(auction_id, actor_id, event_type, metadata)
  values (v_a.id, v_user, 'SUCCESSOR_ACCEPTED', jsonb_build_object('order_id', v_order));

  return jsonb_build_object('success', true, 'status', 'AWAITING_PAYMENT', 'orderId', v_order);
end;
$$;
revoke all on function public.respond_to_successor_offer(uuid, boolean) from public;
grant execute on function public.respond_to_successor_offer(uuid, boolean) to authenticated;
