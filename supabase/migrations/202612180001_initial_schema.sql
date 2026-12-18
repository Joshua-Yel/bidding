create extension if not exists pgcrypto;

create type public.listing_type as enum ('AUCTION','FIXED_PRICE','AUCTION_WITH_BUY_NOW');
create type public.listing_condition as enum ('NEW','LIKE_NEW','USED','FOR_PARTS');
create type public.listing_status as enum ('DRAFT','PENDING_REVIEW','SCHEDULED','ACTIVE','ENDED','SOLD','UNSOLD','REJECTED','REMOVED','ARCHIVED');
create type public.auction_status as enum ('SCHEDULED','ACTIVE','AWAITING_PAYMENT','PAYMENT_COMPLETED','FULFILLMENT','COMPLETED','RESOLUTION_REQUIRED','NO_SALE','CANCELLED');
create type public.buy_now_policy as enum ('UNTIL_FIRST_BID','UNTIL_RESERVE_MET','UNTIL_AUCTION_END');
create type public.order_status as enum ('PENDING_PAYMENT','PAID','PREPARING','SHIPPED','DELIVERED','COMPLETED','CANCELLED','PAYMENT_EXPIRED','DISPUTED');
create type public.offer_status as enum ('PENDING','ACCEPTED','DECLINED','COUNTERED','EXPIRED','WITHDRAWN','CONVERTED_TO_ORDER');

create table public.platform_settings (
  id boolean primary key default true check (id=true),
  winner_payment_hours int not null default 24 check (winner_payment_hours between 1 and 168),
  successor_response_hours int not null default 24 check (successor_response_hours between 1 and 168),
  offer_expiry_hours int not null default 48 check (offer_expiry_hours between 1 and 168),
  anti_sniping_window_seconds int not null default 120 check (anti_sniping_window_seconds between 0 and 3600),
  anti_sniping_extension_seconds int not null default 120 check (anti_sniping_extension_seconds between 0 and 3600),
  minimum_bid_increment_minor bigint not null default 1000 check (minimum_bid_increment_minor>0),
  updated_at timestamptz not null default now()
);
insert into public.platform_settings(id) values(true) on conflict(id) do nothing;
alter table public.platform_settings enable row level security;

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default 'Marketplace member',
  username text unique,
  avatar_path text,
  phone text,
  phone_verified_at timestamptz,
  email_verified_at timestamptz,
  account_status text not null default 'ACTIVE' check (account_status in ('ACTIVE','RESTRICTED','SUSPENDED')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.seller_profiles (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  seller_type text not null default 'INDIVIDUAL' check (seller_type in ('INDIVIDUAL','BUSINESS')),
  store_name text,
  bio text,
  verification_level text not null default 'BASIC' check (verification_level in ('BASIC','IDENTITY','BUSINESS')),
  is_accepting_orders boolean not null default true,
  created_at timestamptz not null default now()
);

create table public.categories (
  id uuid primary key default gen_random_uuid(),
  parent_id uuid references public.categories(id),
  name text not null,
  slug text not null unique,
  description text,
  sort_order int not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table public.listings (
  id uuid primary key default gen_random_uuid(),
  seller_id uuid not null references public.profiles(id),
  category_id uuid not null references public.categories(id),
  listing_type public.listing_type not null,
  status public.listing_status not null default 'DRAFT',
  title text not null check (char_length(title) between 8 and 140),
  slug text not null unique,
  description text not null check (char_length(description) between 20 and 10000),
  condition public.listing_condition not null,
  quantity int not null default 1 check (quantity > 0),
  location_city text not null,
  location_region text,
  shipping_details text not null,
  fixed_price_minor bigint check (fixed_price_minor is null or fixed_price_minor > 0),
  offer_enabled boolean not null default false,
  view_count bigint not null default 0,
  published_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint fixed_price_required check (
    (listing_type in ('AUCTION','AUCTION_WITH_BUY_NOW') and fixed_price_minor is null and offer_enabled = false)
    or (listing_type = 'FIXED_PRICE' and fixed_price_minor is not null)
  )
);

create table public.listing_images (
  id uuid primary key default gen_random_uuid(),
  listing_id uuid not null references public.listings(id) on delete cascade,
  storage_path text not null,
  alt_text text,
  sort_order int not null default 0,
  created_at timestamptz not null default now(),
  unique(listing_id, storage_path)
);

create table public.auctions (
  id uuid primary key default gen_random_uuid(),
  listing_id uuid not null unique references public.listings(id),
  status public.auction_status not null default 'SCHEDULED',
  starting_price_minor bigint not null check (starting_price_minor > 0),
  current_price_minor bigint not null check (current_price_minor > 0),
  min_increment_minor bigint not null check (min_increment_minor > 0),
  reserve_price_minor bigint check (reserve_price_minor is null or reserve_price_minor > starting_price_minor),
  reserve_met_at timestamptz,
  buy_now_price_minor bigint check (buy_now_price_minor is null or buy_now_price_minor > starting_price_minor),
  buy_now_policy public.buy_now_policy,
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  bid_count int not null default 0 check (bid_count >= 0),
  bidder_count int not null default 0 check (bidder_count >= 0),
  extension_count int not null default 0,
  version bigint not null default 1,
  winner_id uuid references public.profiles(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (ends_at > starts_at),
  check ((buy_now_policy = 'UNTIL_RESERVE_MET' and reserve_price_minor is not null) or buy_now_policy is distinct from 'UNTIL_RESERVE_MET'),
  check ((buy_now_price_minor is null and buy_now_policy is null) or (buy_now_price_minor is not null and buy_now_policy is not null))
);

create table public.bids (
  id uuid primary key default gen_random_uuid(),
  auction_id uuid not null references public.auctions(id),
  bidder_id uuid not null references public.profiles(id),
  amount_minor bigint not null check (amount_minor > 0),
  accepted_at timestamptz not null default now(),
  idempotency_key uuid not null,
  unique(bidder_id, idempotency_key)
);

create index bids_auction_amount_idx on public.bids(auction_id, amount_minor desc, accepted_at asc);
create index auctions_status_ends_idx on public.auctions(status, ends_at);
create index listings_public_category_idx on public.listings(status, category_id, published_at desc);
create index listings_seller_idx on public.listings(seller_id, created_at desc);

create table public.auction_events (
  id uuid primary key default gen_random_uuid(),
  auction_id uuid not null references public.auctions(id),
  actor_id uuid references public.profiles(id),
  event_type text not null,
  metadata jsonb not null default '{}'::jsonb,
  idempotency_key uuid,
  created_at timestamptz not null default now()
);

create table public.orders (
  id uuid primary key default gen_random_uuid(),
  listing_id uuid not null references public.listings(id),
  auction_id uuid references public.auctions(id),
  buyer_id uuid not null references public.profiles(id),
  seller_id uuid not null references public.profiles(id),
  status public.order_status not null default 'PENDING_PAYMENT',
  item_subtotal_minor bigint not null check (item_subtotal_minor > 0),
  shipping_minor bigint not null default 0 check (shipping_minor >= 0),
  currency char(3) not null default 'PHP',
  payment_due_at timestamptz,
  paid_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create unique index one_open_order_per_auction on public.orders(auction_id) where auction_id is not null and status in ('PENDING_PAYMENT','PAID','PREPARING','SHIPPED','DELIVERED','COMPLETED','DISPUTED');

create table public.offers (
  id uuid primary key default gen_random_uuid(),
  listing_id uuid not null references public.listings(id),
  buyer_id uuid not null references public.profiles(id),
  seller_id uuid not null references public.profiles(id),
  amount_minor bigint not null check (amount_minor > 0),
  status public.offer_status not null default 'PENDING',
  expires_at timestamptz not null,
  order_id uuid references public.orders(id),
  created_at timestamptz not null default now()
);
create index offers_listing_buyer_idx on public.offers(listing_id,buyer_id,created_at desc);

create table public.offer_events (
  id uuid primary key default gen_random_uuid(),
  offer_id uuid not null references public.offers(id) on delete cascade,
  actor_id uuid references public.profiles(id),
  action text not null,
  amount_minor bigint,
  created_at timestamptz not null default now()
);



create table public.auction_resolutions (
  id uuid primary key default gen_random_uuid(),
  auction_id uuid not null references public.auctions(id),
  seller_id uuid not null references public.profiles(id),
  resolution text not null check (resolution in ('OFFER_TO_NEXT_BIDDER','RELIST','END_WITHOUT_SALE')),
  status text not null default 'OPEN' check (status in ('OPEN','COMPLETED','EXPIRED')),
  created_at timestamptz not null default now()
);
create unique index one_open_resolution_per_auction on public.auction_resolutions(auction_id) where status='OPEN';
create table public.successor_offers (
  id uuid primary key default gen_random_uuid(),
  auction_id uuid not null references public.auctions(id),
  resolution_id uuid not null references public.auction_resolutions(id),
  bidder_id uuid not null references public.profiles(id),
  amount_minor bigint not null check (amount_minor>0),
  status text not null default 'PENDING' check (status in ('PENDING','ACCEPTED','DECLINED','EXPIRED')),
  response_deadline timestamptz not null,
  created_at timestamptz not null default now()
);
create unique index one_pending_successor_per_auction on public.successor_offers(auction_id) where status='PENDING';
alter table public.auction_resolutions enable row level security;
alter table public.successor_offers enable row level security;

create table public.watchlists (
  user_id uuid not null references public.profiles(id) on delete cascade,
  listing_id uuid not null references public.listings(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key(user_id,listing_id)
);

create table public.listing_questions (
  id uuid primary key default gen_random_uuid(),
  listing_id uuid not null references public.listings(id),
  author_id uuid not null references public.profiles(id),
  question text not null check (char_length(question) between 5 and 1000),
  is_hidden boolean not null default false,
  created_at timestamptz not null default now()
);
create table public.listing_answers (
  id uuid primary key default gen_random_uuid(),
  question_id uuid not null references public.listing_questions(id) on delete cascade,
  author_id uuid not null references public.profiles(id),
  answer text not null check (char_length(answer) between 1 and 2000),
  created_at timestamptz not null default now()
);

create table public.conversations (
  id uuid primary key default gen_random_uuid(),
  listing_id uuid references public.listings(id),
  created_at timestamptz not null default now()
);
create table public.conversation_members (
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  primary key(conversation_id,user_id)
);
create table public.messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  sender_id uuid not null references public.profiles(id),
  body text not null check (char_length(body) between 1 and 5000),
  created_at timestamptz not null default now()
);

create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  type text not null,
  title text not null,
  body text not null,
  read_at timestamptz,
  created_at timestamptz not null default now()
);

create table public.idempotency_records (
  user_id uuid not null references public.profiles(id),
  idempotency_key uuid not null,
  operation text not null,
  result jsonb not null,
  created_at timestamptz not null default now(),
  primary key(user_id,idempotency_key,operation)
);

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public
as $$
begin
  insert into public.profiles(id,display_name,email_verified_at)
  values(new.id,coalesce(new.raw_user_meta_data->>'full_name','Marketplace member'),new.email_confirmed_at)
  on conflict(id) do nothing;
  return new;
end;
$$;
create trigger on_auth_user_created after insert on auth.users
for each row execute procedure public.handle_new_user();

create or replace function public.place_bid(
  p_auction_id uuid,
  p_amount_minor bigint,
  p_idempotency_key uuid
) returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user uuid := auth.uid();
  v_settings public.platform_settings%rowtype;
  v_auction public.auctions%rowtype;
  v_seller uuid;
  v_now timestamptz;
  v_bid_id uuid;
  v_new_end timestamptz;
  v_reserve_met boolean;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if p_idempotency_key is null then raise exception 'Idempotency key required'; end if;
  if p_amount_minor is null or p_amount_minor <= 0 then raise exception 'Enter a valid bid amount'; end if;

  select * into v_auction from public.auctions where id=p_auction_id for update;
  if not found then raise exception 'Auction not found'; end if;
  v_now := clock_timestamp();
  select * into v_settings from public.platform_settings where id=true;

  select seller_id into v_seller from public.listings where id=v_auction.listing_id;
  if v_seller = v_user then raise exception 'You cannot bid on your own listing'; end if;

  if exists(select 1 from public.bids where bidder_id=v_user and idempotency_key=p_idempotency_key) then
    select id into v_bid_id from public.bids where bidder_id=v_user and idempotency_key=p_idempotency_key;
    return jsonb_build_object('accepted',true,'bidId',v_bid_id,'duplicate',true);
  end if;

  if v_auction.status <> 'ACTIVE' then raise exception 'This auction is not active'; end if;
  if v_now < v_auction.starts_at then raise exception 'This auction has not started'; end if;
  if v_now >= v_auction.ends_at then raise exception 'Bidding has ended'; end if;

  if exists(select 1 from public.profiles where id=v_user and account_status <> 'ACTIVE') then
    raise exception 'Your account is not eligible to bid';
  end if;

  if p_amount_minor < v_auction.current_price_minor + v_auction.min_increment_minor then
    raise exception 'Your bid must be at least % centavos', v_auction.current_price_minor + v_auction.min_increment_minor;
  end if;

  insert into public.bids(auction_id,bidder_id,amount_minor,idempotency_key)
  values(p_auction_id,v_user,p_amount_minor,p_idempotency_key)
  returning id into v_bid_id;

  v_new_end := v_auction.ends_at;
  if v_auction.ends_at - v_now <= make_interval(secs => v_settings.anti_sniping_window_seconds) then
    v_new_end := v_auction.ends_at + make_interval(secs => v_settings.anti_sniping_extension_seconds);
  end if;
  v_reserve_met := v_auction.reserve_price_minor is not null and p_amount_minor >= v_auction.reserve_price_minor;

  update public.auctions set
    current_price_minor=p_amount_minor,
    bid_count=bid_count+1,
    bidder_count=(select count(distinct bidder_id) from public.bids where auction_id=p_auction_id),
    ends_at=v_new_end,
    extension_count=extension_count + case when v_new_end > v_auction.ends_at then 1 else 0 end,
    reserve_met_at=case when v_reserve_met and reserve_met_at is null then v_now else reserve_met_at end,
    version=version+1,
    updated_at=v_now
  where id=p_auction_id;

  insert into public.auction_events(auction_id,actor_id,event_type,metadata,idempotency_key)
  values(p_auction_id,v_user,'BID_ACCEPTED',jsonb_build_object('bid_id',v_bid_id,'amount_minor',p_amount_minor,'ends_at',v_new_end),p_idempotency_key);

  if v_new_end > v_auction.ends_at then
    insert into public.auction_events(auction_id,actor_id,event_type,metadata)
    values(p_auction_id,v_user,'AUCTION_EXTENDED',jsonb_build_object('previous_ends_at',v_auction.ends_at,'ends_at',v_new_end));
  end if;
  if v_reserve_met and v_auction.reserve_met_at is null then
    insert into public.auction_events(auction_id,actor_id,event_type,metadata)
    values(p_auction_id,v_user,'RESERVE_MET','{}'::jsonb);
  end if;

  return jsonb_build_object('accepted',true,'bidId',v_bid_id,'currentPriceMinor',p_amount_minor,'endsAt',v_new_end,'version',v_auction.version+1);
end;
$$;

create or replace function public.buy_now(p_auction_id uuid,p_idempotency_key uuid)
returns jsonb language plpgsql security definer set search_path=public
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
  if p_idempotency_key is null then raise exception 'Idempotency key required'; end if;
  select result into v_cached from public.idempotency_records where user_id=v_user and idempotency_key=p_idempotency_key and operation='BUY_NOW';
  if v_cached is not null then return v_cached; end if;
  select * into v_a from public.auctions where id=p_auction_id for update;
  if not found then raise exception 'Auction not found'; end if;
  v_now := clock_timestamp();
  select * into v_settings from public.platform_settings where id=true;
  select * into v_l from public.listings where id=v_a.listing_id;
  if v_l.seller_id=v_user then raise exception 'You cannot buy your own listing'; end if;
  if v_a.status <> 'ACTIVE' or v_now >= v_a.ends_at then raise exception 'Buy Now is no longer available'; end if;
  if v_a.buy_now_price_minor is null or v_a.buy_now_policy is null then raise exception 'Buy Now is not enabled'; end if;
  if v_a.buy_now_price_minor<=v_a.current_price_minor then raise exception 'Buy Now price must be higher than the current bid'; end if;
  if v_a.buy_now_policy='UNTIL_FIRST_BID' and v_a.bid_count>0 then raise exception 'Buy Now ended after the first bid'; end if;
  if v_a.buy_now_policy='UNTIL_RESERVE_MET' and v_a.reserve_met_at is not null then raise exception 'Buy Now ended because the reserve was met'; end if;
  insert into public.orders(listing_id,auction_id,buyer_id,seller_id,item_subtotal_minor,payment_due_at)
  values(v_l.id,v_a.id,v_user,v_l.seller_id,v_a.buy_now_price_minor,v_now+make_interval(hours => v_settings.winner_payment_hours))
  returning id into v_order;
  update public.auctions set status='AWAITING_PAYMENT',winner_id=v_user,version=version+1,updated_at=v_now where id=v_a.id;
  update public.listings set status='SOLD',updated_at=v_now where id=v_l.id;
  insert into public.auction_events(auction_id,actor_id,event_type,metadata,idempotency_key)
  values(v_a.id,v_user,'BUY_NOW_COMPLETED',jsonb_build_object('order_id',v_order),p_idempotency_key);
  v_cached := jsonb_build_object('success',true,'orderId',v_order);
  insert into public.idempotency_records(user_id,idempotency_key,operation,result) values(v_user,p_idempotency_key,'BUY_NOW',v_cached);
  return v_cached;
end;
$$;


create table public.addresses (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  recipient_name text not null,
  phone text not null,
  address_line_1 text not null,
  address_line_2 text,
  barangay text,
  city text not null,
  province text not null,
  postal_code text not null,
  country char(2) not null default 'PH',
  is_default boolean not null default false,
  created_at timestamptz not null default now()
);
create index addresses_user_idx on public.addresses(user_id);
create table public.verification_documents (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id),
  document_type text not null,
  storage_path text not null,
  status text not null default 'PENDING' check (status in ('PENDING','APPROVED','REJECTED')),
  reviewer_id uuid references public.profiles(id),
  reviewed_at timestamptz,
  created_at timestamptz not null default now()
);
create table public.payments (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id),
  provider text not null,
  provider_reference text,
  status text not null default 'PENDING' check (status in ('PENDING','AUTHORIZED','CAPTURED','FAILED','REFUNDED','PARTIALLY_REFUNDED','CHARGEBACK')),
  amount_minor bigint not null check (amount_minor>0),
  currency char(3) not null default 'PHP',
  idempotency_key text,
  provider_payload jsonb not null default '{}'::jsonb,
  confirmed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create unique index payments_provider_reference_unique on public.payments(provider,provider_reference) where provider_reference is not null;
create table public.payouts (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id),
  seller_id uuid not null references public.profiles(id),
  provider text,
  provider_reference text,
  status text not null default 'PENDING' check (status in ('PENDING','PROCESSING','PAID','FAILED','HELD','REVERSED')),
  amount_minor bigint not null check (amount_minor>=0),
  currency char(3) not null default 'PHP',
  paid_at timestamptz,
  created_at timestamptz not null default now()
);
create table public.shipments (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id),
  carrier text,
  tracking_number text,
  status text not null default 'PENDING' check (status in ('PENDING','PREPARING','SHIPPED','IN_TRANSIT','DELIVERED','RETURNED','LOST')),
  shipping_fee_minor bigint not null default 0 check (shipping_fee_minor>=0),
  shipped_at timestamptz,
  delivered_at timestamptz,
  tracking_url text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create table public.inventory_reservations (
  id uuid primary key default gen_random_uuid(),
  listing_id uuid not null references public.listings(id),
  buyer_id uuid not null references public.profiles(id),
  order_id uuid not null references public.orders(id),
  quantity int not null check (quantity>0),
  status text not null default 'ACTIVE' check (status in ('ACTIVE','CONSUMED','RELEASED','EXPIRED')),
  expires_at timestamptz not null,
  created_at timestamptz not null default now()
);
create table public.reviews (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id),
  reviewer_id uuid not null references public.profiles(id),
  reviewee_id uuid not null references public.profiles(id),
  rating int not null check (rating between 1 and 5),
  comment text,
  status text not null default 'PUBLISHED' check (status in ('PENDING','PUBLISHED','HIDDEN')),
  created_at timestamptz not null default now(),
  unique(order_id,reviewer_id)
);
create table public.disputes (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id),
  opened_by uuid not null references public.profiles(id),
  reason text not null,
  description text not null,
  status text not null default 'OPEN' check (status in ('OPEN','UNDER_REVIEW','RESOLVED','REJECTED','CLOSED')),
  resolution text,
  assigned_to uuid references public.profiles(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create table public.dispute_evidence (
  id uuid primary key default gen_random_uuid(),
  dispute_id uuid not null references public.disputes(id) on delete cascade,
  uploaded_by uuid not null references public.profiles(id),
  storage_path text not null,
  description text,
  created_at timestamptz not null default now()
);
create table public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references public.profiles(id),
  target_type text not null check (target_type in ('USER','LISTING','MESSAGE','QUESTION')),
  target_id uuid not null,
  reason text not null,
  details text,
  status text not null default 'OPEN' check (status in ('OPEN','REVIEWING','ACTIONED','DISMISSED')),
  created_at timestamptz not null default now()
);
create table public.audit_logs (
  id uuid primary key default gen_random_uuid(),
  actor_id uuid references public.profiles(id),
  action text not null,
  entity_type text not null,
  entity_id uuid,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);
create table public.outbox_events (
  id uuid primary key default gen_random_uuid(),
  event_type text not null,
  aggregate_type text not null,
  aggregate_id uuid not null,
  payload jsonb not null,
  status text not null default 'PENDING' check (status in ('PENDING','PROCESSING','PUBLISHED','FAILED')),
  attempts int not null default 0,
  available_at timestamptz not null default now(),
  processed_at timestamptz,
  created_at timestamptz not null default now()
);
create index outbox_pending_idx on public.outbox_events(status,available_at) where status in ('PENDING','FAILED');
create table public.listing_snapshots (
  order_id uuid primary key references public.orders(id) on delete cascade,
  listing_id uuid not null references public.listings(id),
  snapshot jsonb not null,
  created_at timestamptz not null default now()
);


alter table public.addresses enable row level security;
alter table public.verification_documents enable row level security;
alter table public.payments enable row level security;
alter table public.payouts enable row level security;
alter table public.shipments enable row level security;
alter table public.inventory_reservations enable row level security;
alter table public.reviews enable row level security;
alter table public.disputes enable row level security;
alter table public.dispute_evidence enable row level security;
alter table public.reports enable row level security;
alter table public.audit_logs enable row level security;
alter table public.outbox_events enable row level security;
alter table public.listing_snapshots enable row level security;

alter table public.profiles enable row level security;
alter table public.seller_profiles enable row level security;
alter table public.categories enable row level security;
alter table public.listings enable row level security;
alter table public.listing_images enable row level security;
alter table public.auctions enable row level security;
alter table public.bids enable row level security;
alter table public.auction_events enable row level security;
alter table public.orders enable row level security;
alter table public.offers enable row level security;
alter table public.offer_events enable row level security;
alter table public.watchlists enable row level security;
alter table public.listing_questions enable row level security;
alter table public.listing_answers enable row level security;
alter table public.conversations enable row level security;
alter table public.conversation_members enable row level security;
alter table public.messages enable row level security;
alter table public.notifications enable row level security;
alter table public.idempotency_records enable row level security;
alter table public.offer_events enable row level security;


create policy "Users manage their own addresses" on public.addresses for all to authenticated using (user_id=auth.uid()) with check (user_id=auth.uid());
create policy "Users read their verification submissions" on public.verification_documents for select to authenticated using (user_id=auth.uid());
create policy "Users submit their verification documents" on public.verification_documents for insert to authenticated with check (user_id=auth.uid());
create policy "Order participants read payment records" on public.payments for select to authenticated using (exists(select 1 from public.orders o where o.id=order_id and (o.buyer_id=auth.uid() or o.seller_id=auth.uid())));
create policy "Sellers read their payout records" on public.payouts for select to authenticated using (seller_id=auth.uid());
create policy "Order participants read shipment records" on public.shipments for select to authenticated using (exists(select 1 from public.orders o where o.id=order_id and (o.buyer_id=auth.uid() or o.seller_id=auth.uid())));
create policy "Order participants read listing snapshots" on public.listing_snapshots for select to authenticated using (exists(select 1 from public.orders o where o.id=order_id and (o.buyer_id=auth.uid() or o.seller_id=auth.uid())));
create policy "Public can read published reviews" on public.reviews for select using (status='PUBLISHED');
create policy "Order participants can review each other" on public.reviews for insert to authenticated with check (reviewer_id=auth.uid() and exists(select 1 from public.orders o where o.id=order_id and o.status='COMPLETED' and ((o.buyer_id=auth.uid() and o.seller_id=reviewee_id) or (o.seller_id=auth.uid() and o.buyer_id=reviewee_id))));
create policy "Order participants can open disputes" on public.disputes for insert to authenticated with check (opened_by=auth.uid() and exists(select 1 from public.orders o where o.id=order_id and (o.buyer_id=auth.uid() or o.seller_id=auth.uid())));
create policy "Dispute participants read disputes" on public.disputes for select to authenticated using (exists(select 1 from public.orders o where o.id=order_id and (o.buyer_id=auth.uid() or o.seller_id=auth.uid())));
create policy "Dispute participants read evidence" on public.dispute_evidence for select to authenticated using (exists(select 1 from public.disputes d join public.orders o on o.id=d.order_id where d.id=dispute_id and (o.buyer_id=auth.uid() or o.seller_id=auth.uid())));
create policy "Dispute participants upload evidence" on public.dispute_evidence for insert to authenticated with check (uploaded_by=auth.uid() and exists(select 1 from public.disputes d join public.orders o on o.id=d.order_id where d.id=dispute_id and (o.buyer_id=auth.uid() or o.seller_id=auth.uid())));
create policy "Users read their own reports" on public.reports for select to authenticated using (reporter_id=auth.uid());
create policy "Users submit reports" on public.reports for insert to authenticated with check (reporter_id=auth.uid());
create policy "Admins read audit logs" on public.audit_logs for select to authenticated using (coalesce(auth.jwt()->'app_metadata'->>'role','')='admin');

create policy "Public can read active categories" on public.categories for select using (is_active=true);
create policy "Public can read published listings" on public.listings for select using (status in ('ACTIVE','SCHEDULED','ENDED','SOLD','UNSOLD'));
create policy "Admins can read listings awaiting review" on public.listings for select to authenticated using (coalesce(auth.jwt()->'app_metadata'->>'role','')='admin');
create policy "Owners can read all own listings" on public.listings for select to authenticated using (seller_id=auth.uid());
create policy "Owners can create draft listings" on public.listings for insert to authenticated with check (seller_id=auth.uid() and status='DRAFT');
create policy "Owners can update own drafts" on public.listings for update to authenticated using (seller_id=auth.uid() and status in ('DRAFT','PENDING_REVIEW')) with check (seller_id=auth.uid() and status in ('DRAFT','PENDING_REVIEW'));
create policy "Public can read listing images" on public.listing_images for select using (exists(select 1 from public.listings l where l.id=listing_id and l.status in ('ACTIVE','SCHEDULED','ENDED','SOLD','UNSOLD')));

create policy "Public can read seller storefront fields" on public.seller_profiles for select using (true);
create policy "Users can create own seller profile" on public.seller_profiles for insert to authenticated with check (user_id=auth.uid());
create policy "Users can update own seller profile" on public.seller_profiles for update to authenticated using (user_id=auth.uid()) with check (user_id=auth.uid());
revoke select on public.seller_profiles from anon,authenticated;
grant select(user_id,seller_type,store_name,bio,verification_level,created_at) on public.seller_profiles to anon,authenticated;
revoke update on public.seller_profiles from anon,authenticated;
grant update(seller_type,store_name,bio,is_accepting_orders) on public.seller_profiles to authenticated;
revoke select on public.profiles from anon,authenticated;
grant select(id,display_name,username,avatar_path,account_status,created_at) on public.profiles to anon,authenticated;
create policy "Public can read profile display fields" on public.profiles for select using (true);
create policy "Users update own profile" on public.profiles for update to authenticated using (id=auth.uid()) with check (id=auth.uid());
revoke update on public.profiles from anon,authenticated;
grant update(display_name,username,avatar_path) on public.profiles to authenticated;
create policy "Public can read auction projections" on public.auctions for select using (true);
revoke select on public.auctions from anon,authenticated;
grant select(id,listing_id,status,starting_price_minor,current_price_minor,min_increment_minor,buy_now_price_minor,buy_now_policy,starts_at,ends_at,bid_count,bidder_count,extension_count,version,created_at,updated_at) on public.auctions to anon,authenticated;
create policy "Bidders can read their own bids" on public.bids for select to authenticated using (bidder_id=auth.uid());
grant select on public.bids to authenticated;
revoke select on public.bids from anon;
revoke select on public.auction_events from anon,authenticated;
create policy "Buyers and sellers read their orders" on public.orders for select to authenticated using (buyer_id=auth.uid() or seller_id=auth.uid());
create policy "Users manage own watchlist" on public.watchlists for all to authenticated using (user_id=auth.uid()) with check (user_id=auth.uid());
create policy "Public can read visible questions" on public.listing_questions for select using (is_hidden=false);
create policy "Signed-in users ask questions" on public.listing_questions for insert to authenticated with check (author_id=auth.uid());
create policy "Public can read answers" on public.listing_answers for select using (true);
create policy "Users can view their own conversation memberships" on public.conversation_members for select to authenticated using (user_id=auth.uid());
create policy "Members read conversations" on public.conversations for select to authenticated using (exists(select 1 from public.conversation_members m where m.conversation_id=id and m.user_id=auth.uid()));
create policy "Members read messages" on public.messages for select to authenticated using (exists(select 1 from public.conversation_members m where m.conversation_id=conversation_id and m.user_id=auth.uid()));
create policy "Members send messages" on public.messages for insert to authenticated with check (sender_id=auth.uid() and exists(select 1 from public.conversation_members m where m.conversation_id=conversation_id and m.user_id=auth.uid()));
create policy "Users read own notifications" on public.notifications for select to authenticated using (user_id=auth.uid());
create policy "Users update own notifications" on public.notifications for update to authenticated using (user_id=auth.uid()) with check (user_id=auth.uid());
create policy "Users read own offers" on public.offers for select to authenticated using (buyer_id=auth.uid() or seller_id=auth.uid());
create policy "Sellers can read their auction resolutions" on public.auction_resolutions for select to authenticated using (seller_id=auth.uid());
create policy "Bidders and listing sellers can read successor offers" on public.successor_offers for select to authenticated using (bidder_id=auth.uid() or exists(select 1 from public.auction_resolutions r where r.id=resolution_id and r.seller_id=auth.uid()));
create policy "Users read events for own offers" on public.offer_events for select to authenticated using (exists(select 1 from public.offers o where o.id=offer_id and (o.buyer_id=auth.uid() or o.seller_id=auth.uid())));

revoke insert,update,delete on public.bids from anon,authenticated;
revoke insert,update,delete on public.auctions from anon,authenticated;
revoke insert,update,delete on public.auction_events from anon,authenticated;
revoke all on function public.place_bid(uuid,bigint,uuid) from public;
grant execute on function public.place_bid(uuid,bigint,uuid) to authenticated;
revoke all on function public.buy_now(uuid,uuid) from public;
grant execute on function public.buy_now(uuid,uuid) to authenticated;


create or replace function public.create_listing_with_auction(p_listing jsonb,p_auction jsonb default '{}'::jsonb)
returns jsonb language plpgsql security definer set search_path=public
as $$
declare
  v_user uuid := auth.uid();
  v_listing_id uuid := gen_random_uuid();
  v_slug text;
  v_type public.listing_type;
  v_condition public.listing_condition;
  v_starts timestamptz;
  v_ends timestamptz;
  v_auction_id uuid;
  v_status public.listing_status;
  v_auction_status public.auction_status;
  v_category uuid;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if exists(select 1 from public.profiles where id=v_user and account_status <> 'ACTIVE') then raise exception 'Your account cannot create listings'; end if;
  v_type := (p_listing->>'listing_type')::public.listing_type;
  v_condition := (p_listing->>'condition')::public.listing_condition;
  v_category := (p_listing->>'category_id')::uuid;
  if not exists(select 1 from public.categories where id=v_category and is_active) then raise exception 'Choose a valid category'; end if;
  if length(coalesce(p_listing->>'title','')) not between 8 and 140 then raise exception 'Title must be between 8 and 140 characters'; end if;
  if length(coalesce(p_listing->>'description','')) not between 20 and 10000 then raise exception 'Description must be between 20 and 10000 characters'; end if;
  if coalesce(p_listing->>'location_city','')='' or coalesce(p_listing->>'shipping_details','')='' then raise exception 'Location and shipping details are required'; end if;
  v_slug := trim(both '-' from regexp_replace(lower(p_listing->>'title'),'[^a-z0-9]+','-','g')) || '-' || substr(v_listing_id::text,1,8);
  insert into public.seller_profiles(user_id) values(v_user) on conflict(user_id) do nothing;

  if v_type='FIXED_PRICE' then
    if coalesce((p_listing->>'fixed_price_minor')::bigint,0)<=0 then raise exception 'Enter a valid fixed price'; end if;
    v_status := 'PENDING_REVIEW';
    insert into public.listings(id,seller_id,category_id,listing_type,status,title,slug,description,condition,quantity,location_city,location_region,shipping_details,fixed_price_minor,offer_enabled)
    values(v_listing_id,v_user,v_category,v_type,v_status,p_listing->>'title',v_slug,p_listing->>'description',v_condition,coalesce((p_listing->>'quantity')::int,1),p_listing->>'location_city',p_listing->>'location_region',p_listing->>'shipping_details',(p_listing->>'fixed_price_minor')::bigint,coalesce((p_listing->>'offer_enabled')::boolean,false));
    return jsonb_build_object('listing_id',v_listing_id,'slug',v_slug,'status',v_status);
  end if;

  v_starts := coalesce((p_auction->>'starts_at')::timestamptz,clock_timestamp());
  v_ends := (p_auction->>'ends_at')::timestamptz;
  if v_ends is null or v_ends<=v_starts then raise exception 'Choose a valid auction end time'; end if;
  if coalesce((p_auction->>'starting_price_minor')::bigint,0)<=0 or coalesce((p_auction->>'min_increment_minor')::bigint,0)<=0 then raise exception 'Starting price and bid increment must be greater than zero'; end if;
  if (p_auction->>'min_increment_minor')::bigint < (select minimum_bid_increment_minor from public.platform_settings where id=true) then raise exception 'Bid increment is below the platform minimum'; end if;
  if v_type='AUCTION_WITH_BUY_NOW' and coalesce((p_auction->>'buy_now_price_minor')::bigint,0)<=0 then raise exception 'Enter a Buy Now price'; end if;
  if v_type='AUCTION_WITH_BUY_NOW' and coalesce(p_auction->>'buy_now_policy','')='' then raise exception 'Choose when Buy Now is available'; end if;
  if v_type='AUCTION' and (p_auction ? 'buy_now_policy' or p_auction ? 'buy_now_price_minor') then raise exception 'Buy Now is not enabled for this listing'; end if;

  v_status := 'PENDING_REVIEW';
  v_auction_status := 'SCHEDULED';
  insert into public.listings(id,seller_id,category_id,listing_type,status,title,slug,description,condition,quantity,location_city,location_region,shipping_details)
  values(v_listing_id,v_user,v_category,v_type,v_status,p_listing->>'title',v_slug,p_listing->>'description',v_condition,coalesce((p_listing->>'quantity')::int,1),p_listing->>'location_city',p_listing->>'location_region',p_listing->>'shipping_details');
  insert into public.auctions(listing_id,status,starting_price_minor,current_price_minor,min_increment_minor,reserve_price_minor,buy_now_price_minor,buy_now_policy,starts_at,ends_at)
  values(v_listing_id,v_auction_status,(p_auction->>'starting_price_minor')::bigint,(p_auction->>'starting_price_minor')::bigint,(p_auction->>'min_increment_minor')::bigint,nullif(p_auction->>'reserve_price_minor','')::bigint,nullif(p_auction->>'buy_now_price_minor','')::bigint,nullif(p_auction->>'buy_now_policy','')::public.buy_now_policy,v_starts,v_ends)
  returning id into v_auction_id;
  return jsonb_build_object('listing_id',v_listing_id,'auction_id',v_auction_id,'slug',v_slug,'status',v_status);
end;
$$;
revoke all on function public.create_listing_with_auction(jsonb,jsonb) from public;
grant execute on function public.create_listing_with_auction(jsonb,jsonb) to authenticated;


create unique index one_open_offer_per_buyer_listing on public.offers(listing_id,buyer_id) where status in ('PENDING','COUNTERED');

create or replace function public.purchase_fixed_price_listing(p_listing_id uuid,p_quantity int,p_idempotency_key uuid)
returns jsonb language plpgsql security definer set search_path=public
as $$
declare
  v_user uuid:=auth.uid(); v_settings public.platform_settings%rowtype; v_listing public.listings%rowtype; v_order uuid; v_cached jsonb; v_total bigint;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if p_quantity is null or p_quantity<1 or p_idempotency_key is null then raise exception 'Invalid purchase request'; end if;
  select * into v_settings from public.platform_settings where id=true;
  select result into v_cached from public.idempotency_records where user_id=v_user and idempotency_key=p_idempotency_key and operation='FIXED_PURCHASE';
  if v_cached is not null then return v_cached; end if;
  select * into v_listing from public.listings where id=p_listing_id for update;
  if not found or v_listing.status<>'ACTIVE' or v_listing.listing_type<>'FIXED_PRICE' then raise exception 'Listing is not available for purchase'; end if;
  if v_listing.seller_id=v_user then raise exception 'You cannot purchase your own listing'; end if;
  if v_listing.quantity<p_quantity then raise exception 'Not enough quantity is available'; end if;
  v_total:=v_listing.fixed_price_minor*p_quantity;
  insert into public.orders(listing_id,buyer_id,seller_id,item_subtotal_minor,payment_due_at)
  values(v_listing.id,v_user,v_listing.seller_id,v_total,clock_timestamp()+make_interval(hours => v_settings.winner_payment_hours)) returning id into v_order;
  update public.listings set quantity=quantity-p_quantity,status=case when quantity-p_quantity=0 then 'SOLD'::public.listing_status else status end,updated_at=clock_timestamp() where id=v_listing.id;
  insert into public.inventory_reservations(listing_id,buyer_id,order_id,quantity,expires_at)
  select v_listing.id,v_user,v_order,p_quantity,payment_due_at from public.orders where id=v_order;
  v_cached:=jsonb_build_object('success',true,'orderId',v_order,'totalMinor',v_total);
  insert into public.idempotency_records(user_id,idempotency_key,operation,result) values(v_user,p_idempotency_key,'FIXED_PURCHASE',v_cached);
  return v_cached;
end;
$$;

create or replace function public.submit_offer(p_listing_id uuid,p_amount_minor bigint,p_idempotency_key uuid)
returns jsonb language plpgsql security definer set search_path=public
as $$
declare
  v_user uuid:=auth.uid(); v_settings public.platform_settings%rowtype; v_listing public.listings%rowtype; v_offer uuid; v_cached jsonb;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if p_amount_minor is null or p_amount_minor<=0 or p_idempotency_key is null then raise exception 'Invalid offer'; end if;
  select * into v_settings from public.platform_settings where id=true;
  select result into v_cached from public.idempotency_records where user_id=v_user and idempotency_key=p_idempotency_key and operation='SUBMIT_OFFER';
  if v_cached is not null then return v_cached; end if;
  select * into v_listing from public.listings where id=p_listing_id for update;
  if not found or v_listing.status<>'ACTIVE' or v_listing.listing_type<>'FIXED_PRICE' or not v_listing.offer_enabled then raise exception 'Offers are not available for this listing'; end if;
  if v_listing.seller_id=v_user then raise exception 'You cannot make an offer on your own listing'; end if;
  if p_amount_minor>=v_listing.fixed_price_minor then raise exception 'Offer must be lower than the asking price'; end if;
  insert into public.offers(listing_id,buyer_id,seller_id,amount_minor,status,expires_at)
  values(v_listing.id,v_user,v_listing.seller_id,p_amount_minor,'PENDING',clock_timestamp()+make_interval(hours => v_settings.offer_expiry_hours)) returning id into v_offer;
  insert into public.offer_events(offer_id,actor_id,action,amount_minor) values(v_offer,v_user,'SUBMITTED',p_amount_minor);
  v_cached:=jsonb_build_object('success',true,'offerId',v_offer);
  insert into public.idempotency_records(user_id,idempotency_key,operation,result) values(v_user,p_idempotency_key,'SUBMIT_OFFER',v_cached);
  return v_cached;
end;
$$;

create or replace function public.respond_to_offer(p_offer_id uuid,p_action text,p_counter_amount_minor bigint default null)
returns jsonb language plpgsql security definer set search_path=public
as $$
declare
  v_user uuid:=auth.uid(); v_settings public.platform_settings%rowtype; v_offer public.offers%rowtype; v_listing public.listings%rowtype; v_order uuid;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  select * into v_settings from public.platform_settings where id=true;
  select * into v_offer from public.offers where id=p_offer_id for update;
  if not found or v_offer.status not in ('PENDING','COUNTERED') or v_offer.expires_at<=clock_timestamp() then raise exception 'Offer is no longer active'; end if;
  select * into v_listing from public.listings where id=v_offer.listing_id for update;
  if p_action='DECLINE' and v_user=v_offer.seller_id then
    update public.offers set status='DECLINED' where id=p_offer_id;
    insert into public.offer_events(offer_id,actor_id,action,amount_minor) values(p_offer_id,v_user,'DECLINED',v_offer.amount_minor);
    return jsonb_build_object('success',true,'status','DECLINED');
  elsif p_action='COUNTER' and v_user=v_offer.seller_id then
    if p_counter_amount_minor is null or p_counter_amount_minor<=v_offer.amount_minor or p_counter_amount_minor>=v_listing.fixed_price_minor then raise exception 'Enter a valid counteroffer amount'; end if;
    update public.offers set status='COUNTERED',amount_minor=p_counter_amount_minor,expires_at=clock_timestamp()+make_interval(hours => v_settings.offer_expiry_hours) where id=p_offer_id;
    insert into public.offer_events(offer_id,actor_id,action,amount_minor) values(p_offer_id,v_user,'COUNTERED',p_counter_amount_minor);
    return jsonb_build_object('success',true,'status','COUNTERED');
  elsif p_action='WITHDRAW_COUNTER' and v_user=v_offer.buyer_id and v_offer.status='COUNTERED' then
    update public.offers set status='WITHDRAWN' where id=p_offer_id;
    insert into public.offer_events(offer_id,actor_id,action,amount_minor) values(p_offer_id,v_user,'WITHDRAWN',v_offer.amount_minor);
    return jsonb_build_object('success',true,'status','WITHDRAWN');
  elsif (p_action='ACCEPT' and v_user=v_offer.seller_id and v_offer.status='PENDING') or (p_action='ACCEPT_COUNTER' and v_user=v_offer.buyer_id and v_offer.status='COUNTERED') then
    if v_listing.status<>'ACTIVE' or v_listing.quantity<1 then raise exception 'Item is no longer available'; end if;
    insert into public.orders(listing_id,buyer_id,seller_id,item_subtotal_minor,payment_due_at)
    values(v_listing.id,v_offer.buyer_id,v_offer.seller_id,v_offer.amount_minor,clock_timestamp()+make_interval(hours => v_settings.winner_payment_hours)) returning id into v_order;
    update public.listings set quantity=quantity-1,status=case when quantity=1 then 'SOLD'::public.listing_status else status end,updated_at=clock_timestamp() where id=v_listing.id;
    insert into public.inventory_reservations(listing_id,buyer_id,order_id,quantity,expires_at)
    select v_listing.id,v_offer.buyer_id,v_order,1,payment_due_at from public.orders where id=v_order;
    update public.offers set status='CONVERTED_TO_ORDER',order_id=v_order where id=p_offer_id;
    insert into public.offer_events(offer_id,actor_id,action,amount_minor) values(p_offer_id,v_user,'ACCEPTED',v_offer.amount_minor);
    return jsonb_build_object('success',true,'status','CONVERTED_TO_ORDER','orderId',v_order);
  end if;
  raise exception 'You are not allowed to perform that offer action';
end;
$$;

create or replace function public.admin_review_listing(p_listing_id uuid,p_approve boolean)
returns jsonb language plpgsql security definer set search_path=public
as $$
declare v_listing public.listings%rowtype; v_now timestamptz:=clock_timestamp(); v_new_status public.listing_status;
begin
  if coalesce(auth.jwt()->'app_metadata'->>'role','')<>'admin' then raise exception 'Admin access required'; end if;
  select * into v_listing from public.listings where id=p_listing_id for update;
  if not found or v_listing.status<>'PENDING_REVIEW' then raise exception 'Listing is not awaiting review'; end if;
  if not p_approve then
    update public.listings set status='REJECTED',updated_at=v_now where id=p_listing_id;
    update public.auctions set status='CANCELLED',updated_at=v_now where listing_id=p_listing_id;
    return jsonb_build_object('success',true,'status','REJECTED');
  end if;
  if exists(select 1 from public.auctions where listing_id=p_listing_id and starts_at>v_now) then v_new_status:='SCHEDULED'; else v_new_status:='ACTIVE'; end if;
  update public.listings set status=v_new_status,published_at=v_now,updated_at=v_now where id=p_listing_id;
  update public.auctions set status=case when starts_at>v_now then 'SCHEDULED'::public.auction_status else 'ACTIVE'::public.auction_status end,updated_at=v_now where listing_id=p_listing_id;
  return jsonb_build_object('success',true,'status',v_new_status);
end;
$$;

create or replace function public.settle_auction(p_auction_id uuid)
returns jsonb language plpgsql security definer set search_path=public
as $$
declare v_settings public.platform_settings%rowtype; v_a public.auctions%rowtype; v_winner uuid; v_amount bigint; v_order uuid; v_now timestamptz:=clock_timestamp();
begin
  if auth.role()<>'service_role' then raise exception 'Service role required'; end if;
  select * into v_settings from public.platform_settings where id=true;
  select * into v_a from public.auctions where id=p_auction_id for update;
  if not found then raise exception 'Auction not found'; end if;
  if v_a.status<>'ACTIVE' then return jsonb_build_object('settled',true,'status',v_a.status); end if;
  if v_a.ends_at>v_now then return jsonb_build_object('settled',false,'reason','NOT_DUE'); end if;
  select b.bidder_id,b.amount_minor into v_winner,v_amount from public.bids b join public.profiles p on p.id=b.bidder_id and p.account_status='ACTIVE' where b.auction_id=p_auction_id order by b.amount_minor desc,b.accepted_at asc limit 1;
  if v_winner is null or (v_a.reserve_price_minor is not null and v_amount<v_a.reserve_price_minor) then
    update public.auctions set status='NO_SALE',version=version+1,updated_at=v_now where id=p_auction_id;
    update public.listings set status='UNSOLD',updated_at=v_now where id=v_a.listing_id;
    insert into public.auction_events(auction_id,event_type,metadata) values(p_auction_id,'NO_SALE','{}'::jsonb);
    return jsonb_build_object('settled',true,'status','NO_SALE');
  end if;
  insert into public.orders(listing_id,auction_id,buyer_id,seller_id,item_subtotal_minor,payment_due_at)
  select l.id,v_a.id,v_winner,l.seller_id,v_amount,v_now+make_interval(hours => v_settings.winner_payment_hours) from public.listings l where l.id=v_a.listing_id
  returning id into v_order;
  update public.auctions set status='AWAITING_PAYMENT',winner_id=v_winner,version=version+1,updated_at=v_now where id=p_auction_id;
  update public.listings set status='ENDED',updated_at=v_now where id=v_a.listing_id;
  insert into public.auction_events(auction_id,event_type,metadata) values(p_auction_id,'WINNER_DECLARED',jsonb_build_object('order_id',v_order));
  return jsonb_build_object('settled',true,'status','AWAITING_PAYMENT','orderId',v_order);
end;
$$;
revoke all on function public.purchase_fixed_price_listing(uuid,int,uuid) from public;
grant execute on function public.purchase_fixed_price_listing(uuid,int,uuid) to authenticated;
revoke all on function public.submit_offer(uuid,bigint,uuid) from public;
grant execute on function public.submit_offer(uuid,bigint,uuid) to authenticated;
revoke all on function public.respond_to_offer(uuid,text,bigint) from public;
grant execute on function public.respond_to_offer(uuid,text,bigint) to authenticated;
revoke all on function public.admin_review_listing(uuid,boolean) from public;
grant execute on function public.admin_review_listing(uuid,boolean) to authenticated;
revoke all on function public.settle_auction(uuid) from public;
grant execute on function public.settle_auction(uuid) to service_role;


revoke all on function public.create_listing_with_auction(jsonb,jsonb) from public;
grant execute on function public.create_listing_with_auction(jsonb,jsonb) to authenticated;

create or replace function public.attach_listing_image(p_listing_id uuid,p_storage_path text,p_alt_text text default null)
returns uuid language plpgsql security definer set search_path=public
as $$
declare v_user uuid:=auth.uid(); v_image uuid;
begin
 if v_user is null then raise exception 'Authentication required'; end if;
 if split_part(p_storage_path,'/',1)<>v_user::text then raise exception 'Invalid image path'; end if;
 if not exists(select 1 from public.listings where id=p_listing_id and seller_id=v_user and status in ('DRAFT','PENDING_REVIEW')) then raise exception 'Listing not found or unavailable'; end if;
 insert into public.listing_images(listing_id,storage_path,alt_text) values(p_listing_id,p_storage_path,p_alt_text) returning id into v_image;
 return v_image;
end;
$$;
revoke all on function public.attach_listing_image(uuid,text,text) from public;
grant execute on function public.attach_listing_image(uuid,text,text) to authenticated;


create or replace function public.select_nonpayment_resolution(p_auction_id uuid,p_resolution text)
returns jsonb language plpgsql security definer set search_path=public
as $$
declare v_user uuid:=auth.uid(); v_settings public.platform_settings%rowtype; v_a public.auctions%rowtype; v_l public.listings%rowtype; v_order public.orders%rowtype; v_bidder uuid; v_amount bigint; v_resolution uuid; v_existing public.auction_resolutions%rowtype; v_successor uuid; v_now timestamptz:=clock_timestamp();
begin
 if v_user is null then raise exception 'Authentication required'; end if;
 select * into v_settings from public.platform_settings where id=true;
 if p_resolution not in ('OFFER_TO_NEXT_BIDDER','RELIST','END_WITHOUT_SALE') then raise exception 'Invalid resolution'; end if;
 select * into v_a from public.auctions where id=p_auction_id for update;
 if not found then raise exception 'Auction not found'; end if;
 select * into v_l from public.listings where id=v_a.listing_id;
 if v_l.seller_id<>v_user then raise exception 'Only the seller can choose this resolution'; end if;
 if v_a.status not in ('AWAITING_PAYMENT','RESOLUTION_REQUIRED') then raise exception 'Auction is not awaiting a non-payment resolution'; end if;
 if v_a.status='AWAITING_PAYMENT' then
   select * into v_order from public.orders where auction_id=p_auction_id and status='PENDING_PAYMENT' for update;
   if not found or v_order.payment_due_at>v_now then raise exception 'Winner payment deadline has not passed'; end if;
   update public.orders set status='PAYMENT_EXPIRED',updated_at=v_now where id=v_order.id;
 end if;
 select * into v_existing from public.auction_resolutions where auction_id=p_auction_id and status='OPEN' order by created_at desc limit 1;
 if found then
   if v_existing.status<>'OPEN' then raise exception 'A resolution has already been completed'; end if;
   if v_existing.resolution<>p_resolution then
     if exists(select 1 from public.successor_offers where auction_id=p_auction_id and status='PENDING' and response_deadline>v_now) then raise exception 'A successor invitation is still pending'; end if;
     update public.auction_resolutions set status='COMPLETED' where id=v_existing.id;
     insert into public.auction_resolutions(auction_id,seller_id,resolution) values(p_auction_id,v_user,p_resolution) returning id into v_resolution;
   else
     v_resolution:=v_existing.id;
   end if;
 else
   insert into public.auction_resolutions(auction_id,seller_id,resolution) values(p_auction_id,v_user,p_resolution) returning id into v_resolution;
 end if;
 if p_resolution='OFFER_TO_NEXT_BIDDER' then
   update public.successor_offers set status='EXPIRED' where auction_id=p_auction_id and status='PENDING' and response_deadline<=v_now;
   if exists(select 1 from public.successor_offers where auction_id=p_auction_id and status='PENDING') then raise exception 'A successor invitation is already pending'; end if;
   select b.bidder_id,b.amount_minor into v_bidder,v_amount
   from public.bids b join public.profiles p on p.id=b.bidder_id and p.account_status='ACTIVE'
   where b.auction_id=p_auction_id and b.bidder_id<>v_a.winner_id
     and not exists(select 1 from public.successor_offers so where so.auction_id=p_auction_id and so.bidder_id=b.bidder_id and so.status in ('DECLINED','EXPIRED','ACCEPTED'))
   order by b.amount_minor desc,b.accepted_at asc limit 1;
   if v_bidder is null then raise exception 'There is no eligible next bidder. Choose another resolution.'; end if;
   insert into public.successor_offers(auction_id,resolution_id,bidder_id,amount_minor,response_deadline)
   values(p_auction_id,v_resolution,v_bidder,v_amount,v_now+make_interval(hours => v_settings.successor_response_hours)) returning id into v_successor;
   update public.auctions set status='RESOLUTION_REQUIRED',updated_at=v_now where id=p_auction_id;
 else
   update public.auction_resolutions set status='COMPLETED' where id=v_resolution;
   update public.auctions set status='NO_SALE',updated_at=v_now where id=p_auction_id;
   update public.listings set status='UNSOLD',updated_at=v_now where id=v_l.id;
 end if;
 insert into public.auction_events(auction_id,actor_id,event_type,metadata)
 values(p_auction_id,v_user,'NONPAYMENT_RESOLUTION_SELECTED',jsonb_build_object('resolution',p_resolution,'successor_offer_id',v_successor));
 return jsonb_build_object('success',true,'resolution',p_resolution,'successorOfferId',v_successor);
end;
$$;

create or replace function public.respond_to_successor_offer(p_successor_offer_id uuid,p_accept boolean)
returns jsonb language plpgsql security definer set search_path=public
as $$
declare v_user uuid:=auth.uid(); v_settings public.platform_settings%rowtype; v_offer public.successor_offers%rowtype; v_a public.auctions%rowtype; v_l public.listings%rowtype; v_order uuid; v_now timestamptz:=clock_timestamp();
begin
 if v_user is null then raise exception 'Authentication required'; end if;
 select * into v_settings from public.platform_settings where id=true;
 select * into v_offer from public.successor_offers where id=p_successor_offer_id for update;
 if not found or v_offer.bidder_id<>v_user or v_offer.status<>'PENDING' then raise exception 'Successor offer is not available'; end if;
 select * into v_a from public.auctions where id=v_offer.auction_id for update;
 if v_offer.response_deadline<=v_now then update public.successor_offers set status='EXPIRED' where id=p_successor_offer_id; update public.auction_resolutions set status='OPEN' where id=v_offer.resolution_id; return jsonb_build_object('success',false,'status','EXPIRED'); end if;
 if not p_accept then
   update public.successor_offers set status='DECLINED' where id=p_successor_offer_id;
   update public.auction_resolutions set status='OPEN' where id=v_offer.resolution_id;
   update public.auctions set status='RESOLUTION_REQUIRED' where id=v_a.id;
   return jsonb_build_object('success',true,'status','DECLINED');
 end if;
 select * into v_l from public.listings where id=v_a.listing_id;
 if v_a.status<>'RESOLUTION_REQUIRED' then raise exception 'Auction resolution is no longer active'; end if;
 insert into public.orders(listing_id,auction_id,buyer_id,seller_id,item_subtotal_minor,payment_due_at)
 values(v_l.id,v_a.id,v_user,v_l.seller_id,v_offer.amount_minor,v_now+make_interval(hours => v_settings.winner_payment_hours)) returning id into v_order;
 update public.successor_offers set status='ACCEPTED' where id=p_successor_offer_id;
 update public.auction_resolutions set status='COMPLETED' where id=v_offer.resolution_id;
 update public.auctions set status='AWAITING_PAYMENT',winner_id=v_user,updated_at=v_now,version=version+1 where id=v_a.id;
 update public.listings set status='ENDED',updated_at=v_now where id=v_l.id;
 insert into public.auction_events(auction_id,actor_id,event_type,metadata)
 values(v_a.id,v_user,'SUCCESSOR_ACCEPTED',jsonb_build_object('order_id',v_order));
 return jsonb_build_object('success',true,'status','AWAITING_PAYMENT','orderId',v_order);
end;
$$;
revoke all on function public.select_nonpayment_resolution(uuid,text) from public;
grant execute on function public.select_nonpayment_resolution(uuid,text) to authenticated;
revoke all on function public.respond_to_successor_offer(uuid,boolean) from public;
grant execute on function public.respond_to_successor_offer(uuid,boolean) to authenticated;


create or replace function public.activate_due_auctions()
returns integer language plpgsql security definer set search_path=public
as $$
declare v_count integer;
begin
 if auth.role()<>'service_role' then raise exception 'Service role required'; end if;
 update public.auctions a set status='ACTIVE',updated_at=clock_timestamp(),version=version+1
 from public.listings l
 where a.listing_id=l.id and a.status='SCHEDULED' and l.status='SCHEDULED'
   and a.starts_at<=clock_timestamp() and a.ends_at>clock_timestamp();
 get diagnostics v_count=row_count;
 update public.listings l set status='ACTIVE',updated_at=clock_timestamp()
 from public.auctions a where a.listing_id=l.id and a.status='ACTIVE' and l.status='SCHEDULED';
 return v_count;
end;
$$;
revoke all on function public.activate_due_auctions() from public;
grant execute on function public.activate_due_auctions() to service_role;


create or replace function public.broadcast_auction_update()
returns trigger language plpgsql security definer set search_path=public,realtime
as $$
begin
  perform realtime.send(
    jsonb_build_object(
      'auctionId',new.id,
      'currentPriceMinor',new.current_price_minor,
      'bidCount',new.bid_count,
      'bidderCount',new.bidder_count,
      'endsAt',new.ends_at,
      'reserveMet',new.reserve_met_at is not null,
      'version',new.version,
      'status',new.status
    ),
    'auction.updated',
    'auction:'||new.id::text,
    false
  );
  return new;
end;
$$;
create trigger auctions_broadcast_update after update on public.auctions
for each row execute function public.broadcast_auction_update();


create or replace function public.start_conversation(p_listing_id uuid)
returns uuid language plpgsql security definer set search_path=public
as $$
declare v_user uuid:=auth.uid(); v_seller uuid; v_conversation uuid;
begin
 if v_user is null then raise exception 'Authentication required'; end if;
 select seller_id into v_seller from public.listings where id=p_listing_id and status in ('ACTIVE','SCHEDULED') for update;
 if not found then raise exception 'Listing is unavailable'; end if;
 if v_seller=v_user then raise exception 'You cannot message yourself'; end if;
 select c.id into v_conversation from public.conversations c
 join public.conversation_members buyer on buyer.conversation_id=c.id and buyer.user_id=v_user
 join public.conversation_members seller on seller.conversation_id=c.id and seller.user_id=v_seller
 where c.listing_id=p_listing_id limit 1;
 if v_conversation is not null then return v_conversation; end if;
 insert into public.conversations(listing_id) values(p_listing_id) returning id into v_conversation;
 insert into public.conversation_members(conversation_id,user_id) values(v_conversation,v_user),(v_conversation,v_seller);
 return v_conversation;
end;
$$;
create or replace function public.answer_listing_question(p_question_id uuid,p_answer text)
returns uuid language plpgsql security definer set search_path=public
as $$
declare v_user uuid:=auth.uid(); v_listing uuid; v_seller uuid; v_answer uuid;
begin
 if v_user is null then raise exception 'Authentication required'; end if;
 if length(trim(coalesce(p_answer,''))) not between 1 and 2000 then raise exception 'Answer must be between 1 and 2000 characters'; end if;
 select q.listing_id,l.seller_id into v_listing,v_seller from public.listing_questions q join public.listings l on l.id=q.listing_id where q.id=p_question_id and not q.is_hidden;
 if not found or v_seller<>v_user then raise exception 'Only the listing seller can answer'; end if;
 insert into public.listing_answers(question_id,author_id,answer) values(p_question_id,v_user,trim(p_answer)) returning id into v_answer;
 return v_answer;
end;
$$;
revoke all on function public.start_conversation(uuid) from public;
grant execute on function public.start_conversation(uuid) to authenticated;
revoke all on function public.answer_listing_question(uuid,text) from public;
grant execute on function public.answer_listing_question(uuid,text) to authenticated;


create or replace function public.capture_order_listing_snapshot()
returns trigger language plpgsql security definer set search_path=public
as $$
declare v_listing public.listings%rowtype;
begin
 select * into v_listing from public.listings where id=new.listing_id;
 new.currency:='PHP';
 insert into public.listing_snapshots(order_id,listing_id,snapshot)
 values(new.id,new.listing_id,jsonb_build_object('title',v_listing.title,'slug',v_listing.slug,'description',v_listing.description,'condition',v_listing.condition,'category_id',v_listing.category_id,'seller_id',v_listing.seller_id,'location_city',v_listing.location_city,'shipping_details',v_listing.shipping_details,'captured_at',clock_timestamp()));
 return new;
end;
$$;
create trigger orders_capture_listing_snapshot before insert on public.orders
for each row execute function public.capture_order_listing_snapshot();


create or replace function public.release_expired_inventory_reservations()
returns integer language plpgsql security definer set search_path=public
as $$
declare v_res public.inventory_reservations%rowtype; v_count integer:=0; v_now timestamptz:=clock_timestamp();
begin
 if auth.role()<>'service_role' then raise exception 'Service role required'; end if;
 for v_res in select * from public.inventory_reservations where status='ACTIVE' and expires_at<=v_now for update skip locked loop
   update public.orders set status='PAYMENT_EXPIRED',updated_at=v_now where id=v_res.order_id and status='PENDING_PAYMENT';
   update public.listings set quantity=quantity+v_res.quantity,status=case when status='SOLD' then 'ACTIVE'::public.listing_status else status end,updated_at=v_now where id=v_res.listing_id;
   update public.inventory_reservations set status='EXPIRED' where id=v_res.id;
   v_count:=v_count+1;
 end loop;
 return v_count;
end;
$$;
revoke all on function public.release_expired_inventory_reservations() from public;
grant execute on function public.release_expired_inventory_reservations() to service_role;


create or replace function public.expire_marketplace_offers()
returns integer language plpgsql security definer set search_path=public
as $$
declare v_count integer;
begin
 if auth.role()<>'service_role' then raise exception 'Service role required'; end if;
 update public.offers set status='EXPIRED' where status in ('PENDING','COUNTERED') and expires_at<=clock_timestamp();
 get diagnostics v_count=row_count;
 return v_count;
end;
$$;
revoke all on function public.expire_marketplace_offers() from public;
grant execute on function public.expire_marketplace_offers() to service_role;

create or replace function public.get_public_auction(p_auction_id uuid)
returns jsonb language sql stable security definer set search_path=public
as $$
  select jsonb_build_object(
    'id',a.id,'listing_id',a.listing_id,'status',a.status,
    'current_price_minor',a.current_price_minor,'bid_count',a.bid_count,
    'bidder_count',a.bidder_count,'starts_at',a.starts_at,'ends_at',a.ends_at,
    'reserve_met',a.reserve_met_at is not null,'version',a.version
  ) from public.auctions a where a.id=p_auction_id;
$$;
grant execute on function public.get_public_auction(uuid) to anon,authenticated;

create view public.public_bid_history with (security_barrier=true) as
  select auction_id, amount_minor, accepted_at from public.bids;
grant select on public.public_bid_history to anon,authenticated;
