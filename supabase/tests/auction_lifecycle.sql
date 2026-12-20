-- Run with: supabase test db
-- Fixtures and all mutations are rolled back at the end of this file.
-- Successor-offer tests cover invitation selection, response deadline, and acceptance.
begin;

create extension if not exists pgtap with schema extensions;
select extensions.plan(155);

-- Isolated users and category for the transaction tests.
insert into auth.users (
  id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at
) values
(
  '00000000-0000-4000-8000-000000000011',
  'authenticated', 'authenticated', 'auction-seller-test@example.invalid', '',
  now(), '{"provider":"email","providers":["email"]}', '{"full_name":"Auction test seller"}', now(), now()
),
(
  '00000000-0000-4000-8000-000000000012',
  'authenticated', 'authenticated', 'auction-buyer-test@example.invalid', '',
  now(), '{"provider":"email","providers":["email"]}', '{"full_name":"Auction test buyer"}', now(), now()
),
(
  '00000000-0000-4000-8000-000000000013',
  'authenticated', 'authenticated', 'auction-restricted-test@example.invalid', '',
  now(), '{"provider":"email","providers":["email"]}', '{"full_name":"Restricted test buyer"}', now(), now()
),
(
  '00000000-0000-4000-8000-000000000014',
  'authenticated', 'authenticated', 'auction-successor-test@example.invalid', '',
  now(), '{"provider":"email","providers":["email"]}', '{"full_name":"Auction successor test buyer"}', now(), now()
);

update public.profiles
set account_status = 'SUSPENDED'
where id = '00000000-0000-4000-8000-000000000013';

insert into public.categories(id, name, slug)
values ('00000000-0000-4000-8000-000000000021', 'Auction test category', 'auction-test-category');

-- A scheduled auction whose complete window elapsed while the worker was down.
insert into public.listings(
  id, seller_id, category_id, listing_type, status, title, slug,
  description, condition, quantity, location_city, shipping_details
) values (
  '00000000-0000-4000-8000-000000000031',
  '00000000-0000-4000-8000-000000000011',
  '00000000-0000-4000-8000-000000000021',
  'AUCTION', 'SCHEDULED', 'Overdue scheduled test auction', 'overdue-scheduled-test-auction',
  'A sufficiently detailed description for the overdue auction test fixture.',
  'USED', 1, 'Quezon City', 'Test shipping arrangement'
);

insert into public.auctions(
  id, listing_id, status, starting_price_minor, current_price_minor,
  min_increment_minor, starts_at, ends_at
) values (
  '00000000-0000-4000-8000-000000000041',
  '00000000-0000-4000-8000-000000000031',
  'SCHEDULED', 10000, 10000, 1000,
  now() - interval '2 days', now() - interval '1 day'
);

select set_config('request.jwt.claim.role', 'service_role', true);
select public.activate_due_auctions();

select extensions.is(
  (select status::text from public.auctions where id = '00000000-0000-4000-8000-000000000041'),
  'ACTIVE',
  'Overdue scheduled auction is activated for recovery'
);
select public.settle_auction('00000000-0000-4000-8000-000000000041');
select extensions.is(
  (select status::text from public.auctions where id = '00000000-0000-4000-8000-000000000041'),
  'NO_SALE',
  'Recovered overdue auction is settled in the same worker pass'
);

-- A winner who missed the payment deadline; relisting must create a clean
-- auction while preserving the original auction and its bid history.
insert into public.listings(
  id, seller_id, category_id, listing_type, status, title, slug,
  description, condition, quantity, location_city, shipping_details
) values (
  '00000000-0000-4000-8000-000000000032',
  '00000000-0000-4000-8000-000000000011',
  '00000000-0000-4000-8000-000000000021',
  'AUCTION', 'ENDED', 'Nonpayment relist test item', 'nonpayment-relist-test-item',
  'A sufficiently detailed description for the nonpayment relist test fixture.',
  'USED', 1, 'Quezon City', 'Test shipping arrangement'
);

insert into public.listing_images(listing_id, storage_path, alt_text, sort_order)
values (
  '00000000-0000-4000-8000-000000000032',
  'test-fixtures/relist-cover.jpg', 'Test cover', 0
);

insert into public.auctions(
  id, listing_id, status, starting_price_minor, current_price_minor,
  min_increment_minor, starts_at, ends_at, winner_id
) values (
  '00000000-0000-4000-8000-000000000042',
  '00000000-0000-4000-8000-000000000032',
  'AWAITING_PAYMENT', 10000, 15000, 1000,
  now() - interval '2 days', now() - interval '1 day',
  '00000000-0000-4000-8000-000000000012'
);

insert into public.orders(
  id, listing_id, auction_id, buyer_id, seller_id, item_subtotal_minor, payment_due_at
) values (
  '00000000-0000-4000-8000-000000000052',
  '00000000-0000-4000-8000-000000000032',
  '00000000-0000-4000-8000-000000000042',
  '00000000-0000-4000-8000-000000000012',
  '00000000-0000-4000-8000-000000000011',
  15000, now() - interval '1 hour'
);

select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000011', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
create temporary table relist_test_result as
select public.select_nonpayment_resolution(
  '00000000-0000-4000-8000-000000000042',
  'RELIST'
) as result;

select extensions.ok(
  (select (result->>'success')::boolean from relist_test_result),
  'Seller relist resolution succeeds after payment expiry'
);
select extensions.is(
  (select l.status::text from public.listings l where l.id = (select (result->>'newListingId')::uuid from relist_test_result)),
  'ACTIVE',
  'Relist creates a new active listing'
);
select extensions.is(
  (select a.status::text from public.auctions a where a.id = (select (result->>'newAuctionId')::uuid from relist_test_result)),
  'ACTIVE',
  'Relist creates a fresh active auction'
);
select extensions.is(
  (select status::text from public.auctions where id = '00000000-0000-4000-8000-000000000042'),
  'NO_SALE',
  'Original auction remains closed and its history is preserved'
);

-- Seller-selected next-bidder resolution: invite, deadline, and acceptance lifecycle.
insert into public.listings(
  id, seller_id, category_id, listing_type, status, title, slug,
  description, condition, quantity, location_city, shipping_details
) values (
  '00000000-0000-4000-8000-000000000034',
  '00000000-0000-4000-8000-000000000011',
  '00000000-0000-4000-8000-000000000021',
  'AUCTION', 'ENDED', 'Successor invitation test item', 'successor-invitation-test-item',
  'A sufficiently detailed description for the successor invitation test fixture.',
  'USED', 1, 'Quezon City', 'Test shipping arrangement'
);

insert into public.auctions(
  id, listing_id, status, starting_price_minor, current_price_minor,
  min_increment_minor, starts_at, ends_at, winner_id, bid_count, bidder_count
) values (
  '00000000-0000-4000-8000-000000000043',
  '00000000-0000-4000-8000-000000000034',
  'AWAITING_PAYMENT', 10000, 15000, 1000,
  now() - interval '2 days', now() - interval '1 day',
  '00000000-0000-4000-8000-000000000012', 2, 2
);

insert into public.orders(
  id, listing_id, auction_id, buyer_id, seller_id, item_subtotal_minor, payment_due_at
) values (
  '00000000-0000-4000-8000-000000000053',
  '00000000-0000-4000-8000-000000000034',
  '00000000-0000-4000-8000-000000000043',
  '00000000-0000-4000-8000-000000000012',
  '00000000-0000-4000-8000-000000000011',
  15000, now() - interval '1 hour'
);

insert into public.bids(auction_id, bidder_id, amount_minor, idempotency_key)
values
  ('00000000-0000-4000-8000-000000000043', '00000000-0000-4000-8000-000000000012', 15000, '00000000-0000-4000-8000-000000000063'),
  ('00000000-0000-4000-8000-000000000043', '00000000-0000-4000-8000-000000000014', 14000, '00000000-0000-4000-8000-000000000064');

select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000011', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
create temporary table successor_test_result as
select public.select_nonpayment_resolution(
  '00000000-0000-4000-8000-000000000043',
  'OFFER_TO_NEXT_BIDDER'
) as result;

select extensions.is(
  (select (result->>'success')::boolean from successor_test_result),
  true,
  'Seller can create a successor invitation after payment expiry'
);
select extensions.is(
  (select bidder_id from public.successor_offers where auction_id = '00000000-0000-4000-8000-000000000043'),
  '00000000-0000-4000-8000-000000000014'::uuid,
  'Highest eligible non-winning bidder receives the invitation'
);
select extensions.ok(
  (select response_deadline > now() from public.successor_offers where auction_id = '00000000-0000-4000-8000-000000000043'),
  'Successor invitation receives a configured future response deadline'
);

select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000014', true);
create temporary table successor_accept_result as
select public.respond_to_successor_offer(
  (select id from public.successor_offers where auction_id = '00000000-0000-4000-8000-000000000043'),
  true
) as result;

select extensions.is(
  (select (result->>'success')::boolean from successor_accept_result),
  true,
  'Invited next bidder can accept the successor offer'
);
select extensions.is(
  (select status::text from public.auctions where id = '00000000-0000-4000-8000-000000000043'),
  'AWAITING_PAYMENT',
  'Accepted successor offer moves the auction to awaiting payment'
);

-- Restore the seller identity before creating the next seller-owned fixture.
select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000011', true);
select set_config('request.jwt.claim.role', 'authenticated', true);

-- A valid buyer purchase must still be allowed to decrement inventory
-- through the listing guard's narrowly-scoped transaction exception.
insert into public.listings(
  id, seller_id, category_id, listing_type, status, title, slug,
  description, condition, quantity, location_city, shipping_details,
  fixed_price_minor, offer_enabled
) values (
  '00000000-0000-4000-8000-000000000033',
  '00000000-0000-4000-8000-000000000011',
  '00000000-0000-4000-8000-000000000021',
  'FIXED_PRICE', 'ACTIVE', 'Fixed price transaction test item', 'fixed-price-transaction-test-item',
  'A sufficiently detailed description for the fixed price test fixture.',
  'USED', 2, 'Quezon City', 'Test shipping arrangement', 10000, true
);

select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000012', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select public.purchase_fixed_price_listing(
  '00000000-0000-4000-8000-000000000033',
  1,
  '00000000-0000-4000-8000-000000000062'
);
select extensions.is(
  (select quantity from public.listings where id = '00000000-0000-4000-8000-000000000033'),
  1,
  'Valid fixed-price buyer transaction can decrement listing inventory'
);
select extensions.ok(
  exists (
    select 1
    from public.orders o
    join public.listing_snapshots s on s.order_id = o.id
    where o.listing_id = '00000000-0000-4000-8000-000000000033'
      and o.buyer_id = '00000000-0000-4000-8000-000000000012'
  ),
  'Order snapshot is written after the order row is created'
);

-- Fixed-price Make an Offer lifecycle: submit, seller counter, buyer accepts.
select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000012', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
create temporary table offer_submit_result as
select public.submit_offer(
  '00000000-0000-4000-8000-000000000033',
  6000,
  '00000000-0000-4000-8000-000000000071'
) as result;

select extensions.is(
  (select (result->>'success')::boolean from offer_submit_result),
  true,
  'Buyer can submit a Make an Offer proposal'
);

select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000011', true);
create temporary table offer_counter_result as
select public.respond_to_offer(
  (select (result->>'offerId')::uuid from offer_submit_result),
  'COUNTER',
  7000
) as result;

select extensions.is(
  (select status::text from public.offers where id = (select (result->>'offerId')::uuid from offer_submit_result)),
  'COUNTERED',
  'Seller can counter an eligible buyer offer'
);

select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000012', true);
create temporary table offer_accept_result as
select public.respond_to_offer(
  (select (result->>'offerId')::uuid from offer_submit_result),
  'ACCEPT_COUNTER',
  null
) as result;

select extensions.is(
  (select status::text from public.offers where id = (select (result->>'offerId')::uuid from offer_submit_result)),
  'CONVERTED_TO_ORDER',
  'Buyer acceptance converts the counteroffer into an order'
);
select extensions.is(
  (select quantity from public.listings where id = '00000000-0000-4000-8000-000000000033'),
  0,
  'Accepted counteroffer reserves the final unit'
);

-- Buy Now must atomically create an order and close the auction/listing.
select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000011', true);
insert into public.listings(
  id, seller_id, category_id, listing_type, status, title, slug,
  description, condition, quantity, location_city, shipping_details
) values (
  '00000000-0000-4000-8000-000000000035',
  '00000000-0000-4000-8000-000000000011',
  '00000000-0000-4000-8000-000000000021',
  'AUCTION_WITH_BUY_NOW', 'ACTIVE', 'Buy Now transaction test item', 'buy-now-transaction-test-item',
  'A sufficiently detailed description for the Buy Now test fixture.',
  'USED', 1, 'Quezon City', 'Test shipping arrangement'
);
insert into public.auctions(
  id, listing_id, status, starting_price_minor, current_price_minor,
  min_increment_minor, buy_now_price_minor, buy_now_policy, starts_at, ends_at
) values (
  '00000000-0000-4000-8000-000000000045',
  '00000000-0000-4000-8000-000000000035',
  'ACTIVE', 10000, 10000, 1000, 25000, 'UNTIL_AUCTION_END',
  now() - interval '1 hour', now() + interval '1 hour'
);

select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000012', true);
create temporary table buy_now_test_result as
select public.buy_now(
  '00000000-0000-4000-8000-000000000045',
  '00000000-0000-4000-8000-000000000072'
) as result;

select extensions.is(
  (select (result->>'success')::boolean from buy_now_test_result),
  true,
  'Eligible buyer can complete Buy Now'
);
select extensions.is(
  (select status::text from public.auctions where id = '00000000-0000-4000-8000-000000000045'),
  'AWAITING_PAYMENT',
  'Buy Now moves the auction into awaiting payment'
);
select extensions.is(
  (select status::text from public.listings where id = '00000000-0000-4000-8000-000000000035'),
  'SOLD',
  'Buy Now marks the listing sold'

);

-- Bidding must enforce increments, update the leader, and extend near-end auctions.
select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000011', true);
insert into public.listings(
  id, seller_id, category_id, listing_type, status, title, slug,
  description, condition, quantity, location_city, shipping_details
) values (
  '00000000-0000-4000-8000-000000000036',
  '00000000-0000-4000-8000-000000000011',
  '00000000-0000-4000-8000-000000000021',
  'AUCTION', 'ACTIVE', 'Bid transaction test item', 'bid-transaction-test-item',
  'A sufficiently detailed description for the bidding test fixture.',
  'USED', 1, 'Quezon City', 'Test shipping arrangement'
);
insert into public.auctions(
  id, listing_id, status, starting_price_minor, current_price_minor,
  min_increment_minor, starts_at, ends_at
) values (
  '00000000-0000-4000-8000-000000000046',
  '00000000-0000-4000-8000-000000000036',
  'ACTIVE', 10000, 10000, 1000, now() - interval '1 hour', now() + interval '60 seconds'
);

select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000012', true);
create temporary table bid_test_result as
select public.place_bid(
  '00000000-0000-4000-8000-000000000046',
  12000,
  '00000000-0000-4000-8000-000000000073'
) as result;

select extensions.is(
  (select (result->>'accepted')::boolean from bid_test_result),
  true,
  'Eligible buyer can place a valid auction bid'
);
select extensions.is(
  (select current_price_minor from public.auctions where id = '00000000-0000-4000-8000-000000000046'),
  12000::bigint,
  'Accepted bid updates the current auction price'
);
select extensions.ok(
  (select ends_at > now() + interval '60 seconds' from public.auctions where id = '00000000-0000-4000-8000-000000000046'),
  'Near-end bid triggers the configured anti-sniping extension'
);

create temporary table bid_duplicate_result as
select public.place_bid(
  '00000000-0000-4000-8000-000000000046',
  12000,
  '00000000-0000-4000-8000-000000000073'
) as result;
select extensions.is(
  (select (result->>'duplicate')::boolean from bid_duplicate_result),
  true,
  'Retrying the same bid idempotency key does not create a second bid'
);

-- A suspended account must not be able to submit a new offer.
select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000013', true);
select extensions.throws_ok(
  $$select public.submit_offer(
    '00000000-0000-4000-8000-000000000033',
    5000,
    '00000000-0000-4000-8000-000000000063'
  )$$,
  'P0001',
  'Your account is not eligible to make offers',
  'Suspended account cannot submit an offer'
);

-- Trigger-only SECURITY DEFINER functions must remain unavailable through RPC.
select extensions.ok(
  not has_function_privilege('anon', 'public.guard_listing_account_status()', 'EXECUTE'),
  'Anonymous users cannot execute the listing status trigger function'
);
select extensions.ok(
  not has_function_privilege('authenticated', 'public.guard_listing_account_status()', 'EXECUTE'),
  'Authenticated users cannot execute the listing status trigger function'
);
select extensions.ok(
  not has_function_privilege('anon', 'public.set_order_currency()', 'EXECUTE'),
  'Anonymous users cannot execute the order currency trigger function'
);
select extensions.ok(
  not has_function_privilege('authenticated', 'public.set_order_currency()', 'EXECUTE'),
  'Authenticated users cannot execute the order currency trigger function'
);

-- Seller workspace SECURITY DEFINER RPCs are authenticated-only.
select extensions.ok(not has_function_privilege('anon', 'public.attach_listing_image(uuid,text,text,integer)', 'EXECUTE'), 'Anonymous users cannot execute attach_listing_image');
select extensions.ok(has_function_privilege('authenticated', 'public.attach_listing_image(uuid,text,text,integer)', 'EXECUTE'), 'Authenticated users can execute attach_listing_image');
select extensions.ok(not has_function_privilege('anon', 'public.save_listing_draft(jsonb,jsonb)', 'EXECUTE'), 'Anonymous users cannot execute save_listing_draft');
select extensions.ok(has_function_privilege('authenticated', 'public.save_listing_draft(jsonb,jsonb)', 'EXECUTE'), 'Authenticated users can execute save_listing_draft');
select extensions.ok(not has_function_privilege('anon', 'public.seller_withdraw_listing(uuid)', 'EXECUTE'), 'Anonymous users cannot execute seller_withdraw_listing');
select extensions.ok(has_function_privilege('authenticated', 'public.seller_withdraw_listing(uuid)', 'EXECUTE'), 'Authenticated users can execute seller_withdraw_listing');
select extensions.ok(not has_function_privilege('anon', 'public.seller_delete_draft(uuid)', 'EXECUTE'), 'Anonymous users cannot execute seller_delete_draft');
select extensions.ok(has_function_privilege('authenticated', 'public.seller_delete_draft(uuid)', 'EXECUTE'), 'Authenticated users can execute seller_delete_draft');
select extensions.ok(not has_function_privilege('anon', 'public.seller_duplicate_listing(uuid)', 'EXECUTE'), 'Anonymous users cannot execute seller_duplicate_listing');
select extensions.ok(has_function_privilege('authenticated', 'public.seller_duplicate_listing(uuid)', 'EXECUTE'), 'Authenticated users can execute seller_duplicate_listing');
select extensions.ok(not has_function_privilege('anon', 'public.seller_submit_draft(uuid)', 'EXECUTE'), 'Anonymous users cannot execute seller_submit_draft');
select extensions.ok(has_function_privilege('authenticated', 'public.seller_submit_draft(uuid)', 'EXECUTE'), 'Authenticated users can execute seller_submit_draft');

select extensions.ok(not has_function_privilege('anon', 'public.attach_listing_image(uuid,text,text)', 'EXECUTE'), 'Anonymous users cannot execute the legacy attach_listing_image overload');
select extensions.ok(has_function_privilege('authenticated', 'public.attach_listing_image(uuid,text,text)', 'EXECUTE'), 'Authenticated users can execute the legacy attach_listing_image overload');


-- Payment expiry restores reserved inventory and is safe to retry.
select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000011', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
insert into public.listings(
  id, seller_id, category_id, listing_type, status, title, slug,
  description, condition, quantity, location_city, shipping_details,
  fixed_price_minor
) values (
  '00000000-0000-4000-8000-000000000037',
  '00000000-0000-4000-8000-000000000011',
  '00000000-0000-4000-8000-000000000021',
  'FIXED_PRICE', 'SOLD', 'Expired reservation test item', 'expired-reservation-test-item',
  'A sufficiently detailed description for the expired reservation test.',
  'USED', 0, 'Quezon City', 'Test shipping arrangement', 10000
);
insert into public.orders(
  id, listing_id, buyer_id, seller_id, status, item_subtotal_minor, payment_due_at
) values (
  '00000000-0000-4000-8000-000000000054',
  '00000000-0000-4000-8000-000000000037',
  '00000000-0000-4000-8000-000000000012',
  '00000000-0000-4000-8000-000000000011',
  'PENDING_PAYMENT', 10000, now() - interval '1 hour'
);
insert into public.inventory_reservations(
  id, listing_id, buyer_id, order_id, quantity, status, expires_at
) values (
  '00000000-0000-4000-8000-000000000074',
  '00000000-0000-4000-8000-000000000037',
  '00000000-0000-4000-8000-000000000012',
  '00000000-0000-4000-8000-000000000054',
  1, 'ACTIVE', now() - interval '1 minute'
);

insert into public.listings(
  id, seller_id, category_id, listing_type, status, title, slug,
  description, condition, quantity, location_city, shipping_details,
  fixed_price_minor, offer_enabled
) values (
  '00000000-0000-4000-8000-000000000038',
  '00000000-0000-4000-8000-000000000011',
  '00000000-0000-4000-8000-000000000021',
  'FIXED_PRICE', 'ACTIVE', 'Expired offer test item', 'expired-offer-test-item',
  'A sufficiently detailed description for the expired offer test.',
  'USED', 1, 'Quezon City', 'Test shipping arrangement', 10000, true
);
insert into public.offers(
  id, listing_id, buyer_id, seller_id, amount_minor, status, expires_at
) values (
  '00000000-0000-4000-8000-000000000075',
  '00000000-0000-4000-8000-000000000038',
  '00000000-0000-4000-8000-000000000012',
  '00000000-0000-4000-8000-000000000011',
  6000, 'PENDING', now() - interval '1 minute'
);

select set_config('request.jwt.claim.role', 'service_role', true);
create temporary table release_expired_result as
select public.release_expired_inventory_reservations() as released;
select extensions.is((select released from release_expired_result), 1, 'Worker releases one expired inventory reservation');
select extensions.is((select status::text from public.orders where id = '00000000-0000-4000-8000-000000000054'), 'PAYMENT_EXPIRED', 'Expired reservation marks its pending order payment-expired');
select extensions.is((select quantity from public.listings where id = '00000000-0000-4000-8000-000000000037'), 1, 'Expired reservation restores the reserved inventory quantity');
select extensions.is((select status::text from public.listings where id = '00000000-0000-4000-8000-000000000037'), 'ACTIVE', 'Restored sold listing becomes active again');
select extensions.is((select status from public.inventory_reservations where id = '00000000-0000-4000-8000-000000000074'), 'EXPIRED', 'Released reservation is marked expired');
select extensions.is(public.release_expired_inventory_reservations(), 0, 'Repeated inventory-release worker pass is idempotent');

create temporary table expire_offers_result as
select public.expire_marketplace_offers() as expired;
select extensions.is((select expired from expire_offers_result), 1, 'Worker expires one overdue marketplace offer');
select extensions.is((select status::text from public.offers where id = '00000000-0000-4000-8000-000000000075'), 'EXPIRED', 'Overdue pending offer transitions to expired');
select extensions.is(public.expire_marketplace_offers(), 0, 'Repeated offer-expiry worker pass is idempotent');

select set_config('request.jwt.claim.role', 'authenticated', true);


-- Seller can explicitly end an unpaid auction without relisting it.
select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000011', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
insert into public.listings(
  id, seller_id, category_id, listing_type, status, title, slug,
  description, condition, quantity, location_city, shipping_details
) values (
  '00000000-0000-4000-8000-000000000039',
  '00000000-0000-4000-8000-000000000011',
  '00000000-0000-4000-8000-000000000021',
  'AUCTION', 'ENDED', 'End without sale test item', 'end-without-sale-test-item',
  'A sufficiently detailed description for the end without sale test fixture.',
  'USED', 1, 'Quezon City', 'Test shipping arrangement'
);
insert into public.auctions(
  id, listing_id, status, starting_price_minor, current_price_minor,
  min_increment_minor, starts_at, ends_at, winner_id
) values (
  '00000000-0000-4000-8000-000000000047',
  '00000000-0000-4000-8000-000000000039',
  'AWAITING_PAYMENT', 10000, 12000, 1000,
  now() - interval '2 days', now() - interval '1 day',
  '00000000-0000-4000-8000-000000000012'
);
insert into public.orders(
  id, listing_id, auction_id, buyer_id, seller_id,
  item_subtotal_minor, payment_due_at
) values (
  '00000000-0000-4000-8000-000000000055',
  '00000000-0000-4000-8000-000000000039',
  '00000000-0000-4000-8000-000000000047',
  '00000000-0000-4000-8000-000000000012',
  '00000000-0000-4000-8000-000000000011',
  12000, now() - interval '1 hour'
);

select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000012', true);
select extensions.throws_ok(
  $throws$select public.select_nonpayment_resolution(
    '00000000-0000-4000-8000-000000000047',
    'END_WITHOUT_SALE'
  )$throws$,
  'P0001',
  'Only the seller can choose this resolution',
  'Buyer cannot choose the seller non-payment resolution'
);

select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000011', true);
create temporary table end_without_sale_result as
select public.select_nonpayment_resolution(
  '00000000-0000-4000-8000-000000000047',
  'END_WITHOUT_SALE'
) as result;
select extensions.is(
  (select (result->>'success')::boolean from end_without_sale_result),
  true,
  'Seller can end an unpaid auction without a sale'
);
select extensions.is(
  (select status::text from public.orders where id = '00000000-0000-4000-8000-000000000055'),
  'PAYMENT_EXPIRED',
  'End-without-sale resolution expires the unpaid winner order'
);
select extensions.is(
  (select status::text from public.auctions where id = '00000000-0000-4000-8000-000000000047'),
  'NO_SALE',
  'End-without-sale resolution closes the auction as no sale'
);
select extensions.is(
  (select status::text from public.listings where id = '00000000-0000-4000-8000-000000000039'),
  'UNSOLD',
  'End-without-sale resolution marks the listing unsold'
);
select extensions.is(
  (select status::text from public.auction_resolutions where auction_id = '00000000-0000-4000-8000-000000000047'),
  'COMPLETED',
  'End-without-sale resolution is recorded as completed'
);


-- Relisting creates a fresh active listing and auction while preserving the old ledger.
select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000011', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
insert into public.listings(
  id, seller_id, category_id, listing_type, status, title, slug,
  description, condition, quantity, location_city, shipping_details,
  fixed_price_minor, offer_enabled
) values (
  '00000000-0000-4000-8000-000000000040',
  '00000000-0000-4000-8000-000000000011',
  '00000000-0000-4000-8000-000000000021',
  'AUCTION', 'ENDED', 'Relist after nonpayment test item', 'relist-after-nonpayment-test-item',
  'A sufficiently detailed description for the relist nonpayment test fixture.',
  'USED', 2, 'Quezon City', 'Test shipping arrangement', null, false
);
insert into public.auctions(
  id, listing_id, status, starting_price_minor, current_price_minor,
  min_increment_minor, starts_at, ends_at, winner_id
) values (
  '00000000-0000-4000-8000-000000000048',
  '00000000-0000-4000-8000-000000000040',
  'AWAITING_PAYMENT', 10000, 12000, 1000,
  now() - interval '2 days', now() - interval '1 day',
  '00000000-0000-4000-8000-000000000012'
);
insert into public.orders(
  id, listing_id, auction_id, buyer_id, seller_id,
  item_subtotal_minor, payment_due_at
) values (
  '00000000-0000-4000-8000-000000000056',
  '00000000-0000-4000-8000-000000000040',
  '00000000-0000-4000-8000-000000000048',
  '00000000-0000-4000-8000-000000000012',
  '00000000-0000-4000-8000-000000000011',
  12000, now() - interval '1 hour'
);
create temporary table relist_resolution_result as
select public.select_nonpayment_resolution(
  '00000000-0000-4000-8000-000000000048',
  'RELIST'
) as result;
select extensions.is(
  (select (result->>'success')::boolean from relist_resolution_result),
  true,
  'Seller can relist an auction after winner non-payment'
);
select extensions.is(
  (select status::text from public.auctions where id = '00000000-0000-4000-8000-000000000048'),
  'NO_SALE',
  'Original auction closes as no sale when relisted'
);
select extensions.is(
  (select status::text from public.listings where id = '00000000-0000-4000-8000-000000000040'),
  'UNSOLD',
  'Original listing is marked unsold when relisted'
);
select extensions.is(
  (select l.status::text from public.listings l cross join relist_resolution_result r where l.id = (r.result->>'newListingId')::uuid),
  'ACTIVE',
  'Relisting creates a new active listing'
);
select extensions.is(
  (select a.status::text from public.auctions a cross join relist_resolution_result r where a.id = (r.result->>'newAuctionId')::uuid),
  'ACTIVE',
  'Relisting creates a fresh active auction'
);
select extensions.is(
  (select count(*)::integer from public.bids b cross join relist_resolution_result r where b.auction_id = (r.result->>'newAuctionId')::uuid),
  0,
  'Fresh relisted auction starts with no copied bids'
);


-- Payment provider metadata is server-only; participants may read safe payment status only.
select extensions.ok(
  not has_table_privilege('anon', 'public.payments', 'SELECT'),
  'Anonymous users cannot read payment records'
);
select extensions.ok(
  not has_table_privilege('authenticated', 'public.payments', 'INSERT'),
  'Authenticated users cannot insert payment records directly'
);
select extensions.ok(
  not has_table_privilege('authenticated', 'public.payments', 'UPDATE'),
  'Authenticated users cannot update payment records directly'
);
select extensions.ok(
  not has_table_privilege('authenticated', 'public.payments', 'DELETE'),
  'Authenticated users cannot delete payment records directly'
);
select extensions.ok(
  not has_column_privilege('authenticated', 'public.payments', 'provider_payload', 'SELECT'),
  'Payment provider payload is not readable by marketplace users'
);
select extensions.ok(
  not has_column_privilege('authenticated', 'public.payments', 'provider_reference', 'SELECT'),
  'Payment provider reference is not readable by marketplace users'
);
select extensions.ok(
  not has_column_privilege('authenticated', 'public.payments', 'idempotency_key', 'SELECT'),
  'Payment idempotency key is not readable by marketplace users'
);
select extensions.ok(
  has_column_privilege('authenticated', 'public.payments', 'status', 'SELECT'),
  'Authenticated order participants can read the safe payment status column'
);


-- Xendit payment session data is private and finalized only by the webhook worker.
select extensions.ok(
  to_regclass('public.xendit_webhook_events') is not null,
  'Xendit webhook event ledger exists'
);
select extensions.ok(
  (select relrowsecurity from pg_class where oid = 'public.xendit_webhook_events'::regclass),
  'Xendit webhook event ledger has row-level security enabled'
);
select extensions.ok(
  not has_table_privilege('anon', 'public.xendit_webhook_events', 'SELECT'),
  'Anonymous users cannot read Xendit webhook events'
);
select extensions.ok(
  not has_table_privilege('authenticated', 'public.xendit_webhook_events', 'SELECT'),
  'Authenticated users cannot read Xendit webhook events'
);
select extensions.ok(
  not has_function_privilege('anon', 'public.finalize_xendit_payment(text,text,uuid,text,text,text,bigint,text,jsonb)', 'EXECUTE'),
  'Anonymous users cannot finalize Xendit payments'
);
select extensions.ok(
  not has_function_privilege('authenticated', 'public.finalize_xendit_payment(text,text,uuid,text,text,text,bigint,text,jsonb)', 'EXECUTE'),
  'Authenticated users cannot finalize Xendit payments'
);
select extensions.ok(
  has_function_privilege('service_role', 'public.finalize_xendit_payment(text,text,uuid,text,text,text,bigint,text,jsonb)', 'EXECUTE'),
  'Only the service role can invoke Xendit payment finalization'
);
select extensions.ok(
  to_regclass('public.payments_one_active_xendit_attempt_per_order') is not null,
  'An order cannot have multiple active or captured Xendit payment attempts'
);


-- Marketplace notifications are private, immutable except for read state,
-- and emitted transactionally from order lifecycle changes.
select extensions.ok(
  exists (select 1 from information_schema.columns where table_schema='public' and table_name='notifications' and column_name='action_url'),
  'Notifications expose a safe in-app destination'
);
select extensions.ok(
  exists (select 1 from information_schema.columns where table_schema='public' and table_name='notifications' and column_name='metadata'),
  'Notifications retain structured event metadata'
);
select extensions.ok(
  (select relrowsecurity from pg_class where oid='public.notifications'::regclass),
  'Notifications enforce row-level security'
);
select extensions.ok(
  not has_table_privilege('authenticated','public.notifications','INSERT'),
  'Users cannot forge notification records'
);
select extensions.ok(
  not has_table_privilege('authenticated','public.notifications','DELETE'),
  'Users cannot delete notification history'
);
select extensions.ok(
  has_column_privilege('authenticated','public.notifications','read_at','UPDATE')
  and not has_column_privilege('authenticated','public.notifications','title','UPDATE'),
  'Users can update read state but cannot rewrite notification content'
);
select extensions.ok(
  exists (
    select 1 from public.notifications
    where user_id='00000000-0000-4000-8000-000000000011'
      and type='NEW_ORDER'
      and metadata->>'order_id'='00000000-0000-4000-8000-000000000056'
      and action_url='/seller/orders'
  ),
  'New order trigger notifies the seller with an order destination'
);
select extensions.ok(
  exists (
    select 1 from public.notifications
    where user_id='00000000-0000-4000-8000-000000000012'
      and type='ORDER_UPDATE'
      and metadata->>'order_id'='00000000-0000-4000-8000-000000000056'
      and metadata->>'status'='PAYMENT_EXPIRED'
  ),
  'Order status trigger notifies the buyer when payment expires'
);


select extensions.ok(
  exists (
    select 1 from public.notifications
    where user_id='00000000-0000-4000-8000-000000000011'
      and type='NEW_BID'
      and metadata->>'auction_id'='00000000-0000-4000-8000-000000000043'
  ),
  'A new auction bid notifies the seller'
);
select extensions.ok(
  exists (
    select 1 from public.notifications
    where user_id='00000000-0000-4000-8000-000000000012'
      and type='OUTBID'
      and metadata->>'auction_id'='00000000-0000-4000-8000-000000000043'
  ),
  'A new higher bid notifies the previous bidder'
);
select extensions.ok(
  exists (
    select 1 from public.notifications
    where user_id='00000000-0000-4000-8000-000000000011'
      and type='NEW_BID'
      and metadata->>'auction_id'='00000000-0000-4000-8000-000000000043'
      and action_url='/seller/listings/00000000-0000-4000-8000-000000000034'
  ),
  'Seller new-bid notification opens the seller listing workspace'
);
select extensions.ok(
  exists (
    select 1 from public.notifications
    where user_id='00000000-0000-4000-8000-000000000012'
      and type='OUTBID'
      and metadata->>'auction_id'='00000000-0000-4000-8000-000000000043'
      and action_url='/auctions/successor-invitation-test-item'
  ),
  'Outbid notification opens the public auction by listing slug'
);
select extensions.ok(
  exists (
    select 1 from public.notifications
    where user_id='00000000-0000-4000-8000-000000000011'
      and type='NEW_OFFER'
      and metadata->>'offer_id'='00000000-0000-4000-8000-000000000075'
  ),
  'A newly submitted offer notifies the seller'
);
select extensions.ok(
  exists (
    select 1 from public.notifications
    where user_id='00000000-0000-4000-8000-000000000012'
      and type='OFFER_UPDATE'
      and metadata->>'offer_id'='00000000-0000-4000-8000-000000000075'
      and metadata->>'status'='EXPIRED'
  ),
  'An offer status change notifies the buyer'
);
select extensions.ok(
  exists (
    select 1 from public.notifications
    where user_id='00000000-0000-4000-8000-000000000014'
      and type='SUCCESSOR_INVITATION'
      and metadata->>'auction_id'='00000000-0000-4000-8000-000000000043'
  ),
  'A successor invitation notifies the invited bidder'
);
select extensions.ok(
  exists (
    select 1 from public.notifications
    where user_id='00000000-0000-4000-8000-000000000011'
      and type='SUCCESSOR_RESPONSE'
      and metadata->>'auction_id'='00000000-0000-4000-8000-000000000043'
  ),
  'A successor response notifies the seller'
);



-- Manual shipping and pickup fulfillment are restricted to the order participants.
select set_config('request.jwt.claim.role', 'authenticated', true);
select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000011', true);
insert into public.listings(
  id, seller_id, category_id, listing_type, status, title, slug,
  description, condition, quantity, location_city, shipping_details,
  fixed_price_minor
) values (
  '00000000-0000-4000-8000-000000000057',
  '00000000-0000-4000-8000-000000000011',
  '00000000-0000-4000-8000-000000000021',
  'FIXED_PRICE', 'SOLD', 'Manual fulfillment shipping test', 'manual-fulfillment-shipping-test',
  'A sufficiently detailed description for the manual fulfillment test.',
  'NEW', 0, 'Quezon City', 'Manual shipping or pickup', 15000
);
insert into public.orders(
  id, listing_id, buyer_id, seller_id, status, item_subtotal_minor
) values (
  '00000000-0000-4000-8000-000000000058',
  '00000000-0000-4000-8000-000000000057',
  '00000000-0000-4000-8000-000000000012',
  '00000000-0000-4000-8000-000000000011',
  'PENDING_PAYMENT', 15000
);

select extensions.throws_ok(
  $throws$select public.buyer_set_order_fulfillment(
    '00000000-0000-4000-8000-000000000058',
    'SHIP',
    '{"recipient_name":"Test Buyer","phone":"09170000000","address_line_1":"1 Test Street","city":"Quezon City","province":"Metro Manila"}'::jsonb
  )$throws$,
  'P0001',
  'Only the buyer can choose fulfillment',
  'Seller cannot set the buyer fulfillment choice'
);

select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000012', true);
select public.buyer_set_order_fulfillment(
  '00000000-0000-4000-8000-000000000058',
  'SHIP',
  '{"recipient_name":"Test Buyer","phone":"09170000000","address_line_1":"1 Test Street","address_line_2":"Unit 2","barangay":"Test Barangay","city":"Quezon City","province":"Metro Manila","postal_code":"1100"}'::jsonb
);
select extensions.is(
  (select fulfillment_method from public.orders where id='00000000-0000-4000-8000-000000000058'),
  'SHIP',
  'Buyer can choose manual shipping for a paid order'
);
select extensions.is(
  (select shipping_address_snapshot->>'recipient_name' from public.orders where id='00000000-0000-4000-8000-000000000058'),
  'Test Buyer',
  'Buyer delivery details are snapshotted on the order'
);
update public.orders set status='PAID' where id='00000000-0000-4000-8000-000000000058';

select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000011', true);
select public.seller_start_order_fulfillment(
  '00000000-0000-4000-8000-000000000058',
  'Manual Courier',
  'TRACK-TEST-58',
  'https://courier.example/track/TRACK-TEST-58',
  'Packed and ready'
);
select extensions.is(
  (select status from public.shipments where order_id='00000000-0000-4000-8000-000000000058'),
  'PREPARING',
  'Seller can create a manual shipment with courier details'
);
select extensions.is(
  (select status::text from public.orders where id='00000000-0000-4000-8000-000000000058'),
  'PREPARING',
  'Starting fulfillment moves the order to preparing'
);
select public.seller_mark_order_shipped('00000000-0000-4000-8000-000000000058');
select extensions.is(
  (select status::text from public.orders where id='00000000-0000-4000-8000-000000000058'),
  'SHIPPED',
  'Seller can mark a prepared order as shipped'
);
select extensions.is(
  (select tracking_number from public.shipments where order_id='00000000-0000-4000-8000-000000000058'),
  'TRACK-TEST-58',
  'Shipment retains its manual tracking number'
);

select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000012', true);
select public.buyer_confirm_order_received('00000000-0000-4000-8000-000000000058');
select extensions.is(
  (select status::text from public.orders where id='00000000-0000-4000-8000-000000000058'),
  'DELIVERED',
  'Buyer confirmation marks the order delivered'
);
select extensions.is(
  (select status from public.shipments where order_id='00000000-0000-4000-8000-000000000058'),
  'DELIVERED',
  'Buyer confirmation marks the shipment delivered'
);

select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000011', true);
select public.seller_complete_order('00000000-0000-4000-8000-000000000058');
select extensions.is(
  (select status::text from public.orders where id='00000000-0000-4000-8000-000000000058'),
  'COMPLETED',
  'Seller can complete an order after buyer delivery confirmation'
);

-- Pickup uses the same order lifecycle without collecting a delivery address.
insert into public.listings(
  id, seller_id, category_id, listing_type, status, title, slug,
  description, condition, quantity, location_city, shipping_details,
  fixed_price_minor
) values (
  '00000000-0000-4000-8000-000000000059',
  '00000000-0000-4000-8000-000000000011',
  '00000000-0000-4000-8000-000000000021',
  'FIXED_PRICE', 'SOLD', 'Pickup fulfillment test', 'pickup-fulfillment-test',
  'A sufficiently detailed description for the pickup fulfillment test.',
  'NEW', 0, 'Quezon City', 'Pickup by arrangement', 8000
);
insert into public.orders(
  id, listing_id, buyer_id, seller_id, status, item_subtotal_minor
) values (
  '00000000-0000-4000-8000-000000000060',
  '00000000-0000-4000-8000-000000000059',
  '00000000-0000-4000-8000-000000000012',
  '00000000-0000-4000-8000-000000000011',
  'PENDING_PAYMENT', 8000
);
select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000012', true);
select public.buyer_set_order_fulfillment(
  '00000000-0000-4000-8000-000000000060', 'PICKUP', null
);
select extensions.is(
  (select fulfillment_method from public.orders where id='00000000-0000-4000-8000-000000000060'),
  'PICKUP',
  'Buyer can choose pickup without entering a delivery address'
);
update public.orders set status='PAID' where id='00000000-0000-4000-8000-000000000060';
select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000011', true);
select public.seller_start_order_fulfillment(
  '00000000-0000-4000-8000-000000000060', null, null, null, 'Pickup at seller location by appointment'
);
select extensions.is(
  (select carrier from public.shipments where order_id='00000000-0000-4000-8000-000000000060'),
  'PICKUP',
  'Pickup fulfillment is recorded without a courier'
);
select public.seller_mark_order_shipped('00000000-0000-4000-8000-000000000060');
select extensions.is(
  (select status::text from public.orders where id='00000000-0000-4000-8000-000000000060'),
  'SHIPPED',
  'Seller can mark a pickup order ready for collection'
);


select extensions.ok(
  not has_table_privilege('anon', 'public.shipments', 'SELECT'),
  'Anonymous users cannot read shipment records'
);
select extensions.ok(
  not has_table_privilege('authenticated', 'public.shipments', 'INSERT'),
  'Authenticated users cannot insert shipment records directly'
);
select extensions.ok(
  not has_function_privilege('anon', 'public.buyer_set_order_fulfillment(uuid,text,jsonb)', 'EXECUTE'),
  'Anonymous users cannot set order fulfillment'
);
select extensions.ok(
  not has_function_privilege('anon', 'public.seller_start_order_fulfillment(uuid,text,text,text,text)', 'EXECUTE'),
  'Anonymous users cannot start seller fulfillment'
);


-- Shipping is quoted and accepted before the buyer can pay.
insert into public.listings(
  id,seller_id,category_id,listing_type,status,title,slug,description,condition,
  quantity,location_city,shipping_details,fixed_price_minor
) values (
  '00000000-0000-4000-8000-000000000061',
  '00000000-0000-4000-8000-000000000011',
  '00000000-0000-4000-8000-000000000021',
  'FIXED_PRICE','SOLD','Shipping quote test item','shipping-quote-test-item',
  'A sufficiently detailed description for the shipping quote test fixture.',
  'NEW',0,'Quezon City','Seller quotes delivery',12000
);
insert into public.orders(
  id,listing_id,buyer_id,seller_id,status,item_subtotal_minor,payment_due_at
) values (
  '00000000-0000-4000-8000-000000000061',
  '00000000-0000-4000-8000-000000000061',
  '00000000-0000-4000-8000-000000000012',
  '00000000-0000-4000-8000-000000000011',
  'PENDING_PAYMENT',12000,now()+interval '1 day'
);
insert into public.inventory_reservations(listing_id,buyer_id,order_id,quantity,expires_at)
select listing_id,buyer_id,id,1,payment_due_at
from public.orders where id='00000000-0000-4000-8000-000000000061';

select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000012',true);
select public.buyer_set_order_fulfillment(
  '00000000-0000-4000-8000-000000000061','SHIP',
  '{"recipient_name":"Quote Buyer","phone":"09170000000","address_line_1":"1 Test Street","city":"Quezon City","province":"Metro Manila"}'::jsonb
);
select extensions.is(
  (select shipping_quote_status from public.orders where id='00000000-0000-4000-8000-000000000061'),
  'REQUESTED',
  'Shipping selection requests a seller quote before payment'
);
select extensions.ok(
  (select payment_due_at is null from public.orders where id='00000000-0000-4000-8000-000000000061'),
  'Shipping request pauses the payment deadline while the seller prepares a quote'
);
select extensions.ok(
  (select shipping_quote_due_at > now() from public.orders where id='00000000-0000-4000-8000-000000000061'),
  'Seller receives the configured payment window to submit a shipping quote'
);
select extensions.ok(
  (select r.expires_at=o.shipping_quote_due_at from public.inventory_reservations r join public.orders o on o.id=r.order_id where r.order_id='00000000-0000-4000-8000-000000000061'),
  'Inventory reservation expires with the seller shipping quote deadline'
);
select extensions.ok(
  (select expires_at > clock_timestamp()
   from public.inventory_reservations
   where order_id='00000000-0000-4000-8000-000000000061'),
  'Inventory remains reserved until the finite seller shipping quote deadline'
);
select extensions.throws_ok(
  $throws$select public.seller_submit_shipping_quote('00000000-0000-4000-8000-000000000061',1250,'Test quote')$throws$,
  'P0001','Only the seller can quote shipping',
  'Buyer cannot submit a seller shipping quote'
);
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000011',true);
select public.seller_submit_shipping_quote(
  '00000000-0000-4000-8000-000000000061',1250,'Courier delivery estimate'
);
select extensions.is(
  (select shipping_quote_status from public.orders where id='00000000-0000-4000-8000-000000000061'),
  'QUOTED',
  'Seller quote is saved and awaits buyer acceptance'
);
select extensions.is(
  (select shipping_minor from public.orders where id='00000000-0000-4000-8000-000000000061'),
  0::bigint,
  'Quoted shipping is not added to the payable total before acceptance'
);
select extensions.throws_ok(
  $throws$select public.buyer_accept_shipping_quote('00000000-0000-4000-8000-000000000061')$throws$,
  'P0001','Only the buyer can accept this quote',
  'Seller cannot accept the buyer shipping quote'
);
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000012',true);
select public.buyer_accept_shipping_quote('00000000-0000-4000-8000-000000000061');
select extensions.is(
  (select shipping_minor from public.orders where id='00000000-0000-4000-8000-000000000061'),
  1250::bigint,
  'Accepted shipping quote becomes the order shipping amount'
);
select extensions.is(
  (select shipping_quote_status from public.orders where id='00000000-0000-4000-8000-000000000061'),
  'ACCEPTED',
  'Accepted quote is locked for payment'
);
select extensions.ok(
  (select payment_due_at > now() from public.orders where id='00000000-0000-4000-8000-000000000061'),
  'Accepting the quote starts a fresh configured payment window'
);
select extensions.ok(
  (select r.expires_at=o.payment_due_at from public.inventory_reservations r join public.orders o on o.id=r.order_id where r.order_id='00000000-0000-4000-8000-000000000061'),
  'Inventory reservation expiry follows the renewed payment deadline'
);
select extensions.ok(
  not has_function_privilege('anon','public.seller_submit_shipping_quote(uuid,bigint,text)','EXECUTE'),
  'Anonymous users cannot submit shipping quotes'
);
select extensions.ok(
  not has_function_privilege('anon','public.buyer_accept_shipping_quote(uuid)','EXECUTE'),
  'Anonymous users cannot accept shipping quotes'
);
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000011',true);
select extensions.throws_ok(
  $throws$select public.seller_submit_shipping_quote('00000000-0000-4000-8000-000000000061',1500,'Changed quote')$throws$,
  'P0001','Shipping quote can no longer be changed',
  'Seller cannot change an accepted shipping quote'
);

select set_config('request.jwt.claim.role','service_role',true);
insert into public.payments(order_id,provider,status,amount_minor,currency,provider_reference)
values (
  '00000000-0000-4000-8000-000000000061',
  'XENDIT','PENDING',13250,'PHP','test-active-session-61'
);
select set_config('request.jwt.claim.role','authenticated',true);
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000012',true);
select extensions.throws_ok(
  $throws$select public.buyer_set_order_fulfillment(
    '00000000-0000-4000-8000-000000000061','PICKUP',null
  )$throws$,
  'P0001',
  'An active checkout session exists. Complete it or wait for it to expire before changing fulfillment',
  'Buyer cannot change fulfillment while an Xendit checkout session is active'
);

select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000011',true);
insert into public.listings(
  id,seller_id,category_id,listing_type,status,title,slug,description,condition,
  quantity,location_city,shipping_details,fixed_price_minor
) values (
  '00000000-0000-4000-8000-000000000062',
  '00000000-0000-4000-8000-000000000011',
  '00000000-0000-4000-8000-000000000021',
  'FIXED_PRICE','SOLD','Pickup before payment test','pickup-before-payment-test',
  'A sufficiently detailed description for the pickup before payment test.',
  'NEW',0,'Quezon City','Pickup available',8000
);
insert into public.orders(
  id,listing_id,buyer_id,seller_id,status,item_subtotal_minor,payment_due_at
) values (
  '00000000-0000-4000-8000-000000000062',
  '00000000-0000-4000-8000-000000000062',
  '00000000-0000-4000-8000-000000000012',
  '00000000-0000-4000-8000-000000000011',
  'PENDING_PAYMENT',8000,now()+interval '1 day'
);
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000012',true);
select public.buyer_set_order_fulfillment(
  '00000000-0000-4000-8000-000000000062','PICKUP',null
);
select extensions.is(
  (select shipping_minor from public.orders where id='00000000-0000-4000-8000-000000000062'),
  0::bigint,
  'Pickup selected before payment has no shipping fee'
);
select extensions.is(
  (select shipping_quote_status from public.orders where id='00000000-0000-4000-8000-000000000062'),
  'NOT_REQUIRED',
  'Pickup does not require a shipping quote'
);


-- A shipping quote pauses the auction winner's payment deadline. The seller
-- must not invoke a non-payment resolution while that deadline is suspended.
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000011',true);
insert into public.listings(
  id,seller_id,category_id,listing_type,status,title,slug,description,condition,
  quantity,location_city,shipping_details
) values (
  '00000000-0000-4000-8000-000000000063',
  '00000000-0000-4000-8000-000000000011',
  '00000000-0000-4000-8000-000000000021',
  'AUCTION','ENDED','Pending shipping quote auction','pending-shipping-quote-auction',
  'A sufficiently detailed description for the pending shipping quote auction.',
  'USED',1,'Quezon City','Seller will quote shipping'
);
insert into public.auctions(
  id,listing_id,status,starting_price_minor,current_price_minor,min_increment_minor,
  starts_at,ends_at,winner_id
) values (
  '00000000-0000-4000-8000-000000000063',
  '00000000-0000-4000-8000-000000000063',
  'AWAITING_PAYMENT',10000,12000,1000,
  now()-interval '2 days',now()-interval '1 day',
  '00000000-0000-4000-8000-000000000012'
);
insert into public.orders(
  id,listing_id,auction_id,buyer_id,seller_id,item_subtotal_minor,payment_due_at
) values (
  '00000000-0000-4000-8000-000000000063',
  '00000000-0000-4000-8000-000000000063',
  '00000000-0000-4000-8000-000000000063',
  '00000000-0000-4000-8000-000000000012',
  '00000000-0000-4000-8000-000000000011',
  12000,null
);
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000011',true);
select extensions.throws_ok(
  $throws$select public.select_nonpayment_resolution('00000000-0000-4000-8000-000000000063','RELIST')$throws$,
  'P0001','Winner payment deadline has not passed',
  'Seller cannot resolve an auction while its shipping quote pauses the payment deadline'
);

update public.orders set status='PAYMENT_EXPIRED' where id='00000000-0000-4000-8000-000000000063';
select public.select_nonpayment_resolution('00000000-0000-4000-8000-000000000063','RELIST');
select extensions.is(
  (select status from public.auctions where id='00000000-0000-4000-8000-000000000063'),
  'NO_SALE',
  'Seller can resolve an auction after the worker has already expired its payment order'
);

select extensions.ok(
  exists (
    select 1 from pg_policies
    where schemaname='public' and tablename='bids'
      and policyname='Sellers can read bids on their listings'
      and cmd='SELECT'
  ),
  'Sellers can read accepted bids on their own listings'
);
select extensions.ok(
  position('/seller/listings/' in pg_get_functiondef('public.notify_marketplace_event()'::regprocedure)) > 0
  and position('/auctions/' in pg_get_functiondef('public.notify_marketplace_event()'::regprocedure)) > 0,
  'Bid notifications use valid seller and buyer listing routes'
);
select extensions.ok(
  position('AUCTION_WON' in pg_get_functiondef('public.settle_auction(uuid)'::regprocedure)) > 0,
  'Auction settlement notifies the winning buyer'
);

-- A completed timed auction creates a buyer-facing win notification and order.
insert into public.listings(
  id,seller_id,category_id,listing_type,status,title,slug,description,condition,
  quantity,location_city,shipping_details
) values (
  '00000000-0000-4000-8000-000000000090',
  '00000000-0000-4000-8000-000000000011',
  '00000000-0000-4000-8000-000000000021',
  'AUCTION','ACTIVE','Winner notification test','winner-notification-test',
  'A sufficiently detailed description for the winner notification test.',
  'USED',1,'Quezon City','Test shipping arrangement'
);
insert into public.auctions(
  id,listing_id,status,starting_price_minor,current_price_minor,min_increment_minor,
  starts_at,ends_at,bid_count,bidder_count
) values (
  '00000000-0000-4000-8000-000000000091',
  '00000000-0000-4000-8000-000000000090',
  'ACTIVE',10000,15000,1000,now()-interval '2 days',now()-interval '1 minute',1,1
);
insert into public.bids(auction_id,bidder_id,amount_minor,idempotency_key)
values (
  '00000000-0000-4000-8000-000000000091',
  '00000000-0000-4000-8000-000000000012',
  15000,
  '00000000-0000-4000-8000-000000000092'
);
select set_config('request.jwt.claim.role','service_role',true);
select public.settle_auction('00000000-0000-4000-8000-000000000091');
select extensions.ok(
  exists (
    select 1 from public.notifications
    where user_id='00000000-0000-4000-8000-000000000012'
      and type='AUCTION_WON'
      and metadata->>'auction_id'='00000000-0000-4000-8000-000000000091'
  ),
  'Auction settlement sends a winning notification to the buyer'
);
select extensions.ok(
  exists (
    select 1 from public.orders
    where auction_id='00000000-0000-4000-8000-000000000091'
      and buyer_id='00000000-0000-4000-8000-000000000012'
      and status='PENDING_PAYMENT'
  ),
  'Auction winner receives a pending-payment order'
);

select extensions.ok(
  exists (
    select 1 from pg_publication_tables
    where pubname='supabase_realtime' and schemaname='public' and tablename='auctions'
  ),
  'Auction rows are published for live price and status updates'
);
select extensions.ok(
  exists (
    select 1 from pg_publication_tables
    where pubname='supabase_realtime' and schemaname='public' and tablename='bids'
  ),
  'Bid rows are published for seller bid activity updates'
);


-- Marketplace reporting: authenticated users can report permitted targets,
-- while only app_metadata administrators can review and close reports.
insert into auth.users (
  id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at
) values (
  '00000000-0000-4000-8000-000000000015',
  'authenticated', 'authenticated', 'auction-admin-test@example.invalid', '',
  now(), '{"provider":"email","providers":["email"],"role":"admin"}',
  '{"full_name":"Marketplace test admin"}', now(), now()
);

select extensions.ok(
  (select relrowsecurity from pg_class where oid='public.reports'::regclass),
  'Marketplace reports have row-level security enabled'
);
select extensions.ok(
  not has_table_privilege('anon','public.reports','SELECT'),
  'Anonymous users cannot read marketplace reports'
);
select extensions.ok(
  not has_table_privilege('authenticated','public.reports','INSERT'),
  'Users cannot insert reports outside the validated reporting RPC'
);
select extensions.ok(
  not has_table_privilege('authenticated','public.reports','UPDATE'),
  'Users cannot alter report status or moderation notes directly'
);
select extensions.ok(
  has_function_privilege('authenticated','public.submit_marketplace_report(text,uuid,text,text)','EXECUTE'),
  'Authenticated users can submit reports through the validated RPC'
);
select extensions.ok(
  not has_function_privilege('anon','public.submit_marketplace_report(text,uuid,text,text)','EXECUTE'),
  'Anonymous users cannot submit marketplace reports'
);

create temporary table report_test_ids(report_id uuid);
select set_config('request.jwt.claim.role','authenticated',true);
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000012',true);
insert into report_test_ids
select public.submit_marketplace_report(
  'LISTING',
  '00000000-0000-4000-8000-000000000090',
  'SUSPECTED_SCAM',
  'Seller is requesting payment outside the platform.'
);
select extensions.is(
  (select r.status from public.reports r join report_test_ids t on t.report_id=r.id),
  'OPEN',
  'Buyer can submit a report for another seller listing'
);
select extensions.throws_ok(
  $throws$select public.submit_marketplace_report(
    'LISTING','00000000-0000-4000-8000-000000000090','SUSPECTED_SCAM','duplicate report'
  )$throws$,
  'P0001','You already have an open report for this item',
  'A reporter cannot create duplicate open reports for the same target'
);
select extensions.throws_ok(
  $throws$select public.submit_marketplace_report(
    'USER','00000000-0000-4000-8000-000000000012','HARASSMENT',null
  )$throws$,
  'P0001','You cannot report your own account',
  'Users cannot report themselves'
);
select extensions.ok(
  exists (
    select 1 from pg_policies
    where schemaname='public' and tablename='reports'
      and policyname='Admins read reports' and cmd='SELECT'
  ),
  'Only app-metadata administrators receive the report inbox read policy'
);

select set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-4000-8000-000000000015","role":"authenticated","app_metadata":{"role":"admin"}}',
  true
);
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000015',true);
select extensions.throws_ok(
  $throws$select public.admin_review_report(
    (select report_id from report_test_ids),'ACTIONED',null
  )$throws$,
  'P0001','Add a resolution note before closing this report',
  'Administrator must record a resolution note before closing a report'
);
select public.admin_review_report(
  (select report_id from report_test_ids),'REVIEWING',null
);
select extensions.is(
  (select status from public.reports r join report_test_ids t on t.report_id=r.id),
  'REVIEWING',
  'Administrator can move a report into review'
);
select public.admin_review_report(
  (select report_id from report_test_ids),
  'ACTIONED',
  'Reviewed and action taken under marketplace policy.'
);
select extensions.ok(
  exists (
    select 1 from public.audit_logs
    where entity_type='REPORT'
      and entity_id=(select report_id from report_test_ids)
      and actor_id='00000000-0000-4000-8000-000000000015'
      and action='REPORT_ACTIONED'
  ),
  'Closing a report writes an administrator audit log'
);
select set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-4000-8000-000000000012","role":"authenticated","app_metadata":{}}',
  true
);
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000012',true);
select extensions.throws_ok(
  $throws$select public.admin_review_report(
    (select report_id from report_test_ids),'DISMISSED','Not an administrator'
  )$throws$,
  'P0001','Administrator access required',
  'Ordinary users cannot review or close marketplace reports'
);

select * from extensions.finish();
rollback;
