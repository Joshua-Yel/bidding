-- Trigger-only SECURITY DEFINER functions must not be callable through PostgREST RPC.
-- PostgreSQL executes trigger functions as part of their owning trigger; these
-- explicit revokes do not affect trigger execution.
revoke all on function public.guard_listing_account_status() from public, anon, authenticated;
revoke all on function public.set_order_currency() from public, anon, authenticated;

-- Load the singleton platform settings row before calculating the successor deadline.
-- Without this initialization, v_settings.successor_response_hours is NULL.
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
