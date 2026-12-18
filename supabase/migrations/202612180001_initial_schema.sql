create extension if not exists pgcrypto;

create type public.listing_type as enum ('AUCTION','FIXED_PRICE','AUCTION_WITH_BUY_NOW');
create type public.listing_condition as enum ('NEW','LIKE_NEW','USED','FOR_PARTS');
create type public.listing_status as enum ('DRAFT','PENDING_REVIEW','SCHEDULED','ACTIVE','ENDED','SOLD','UNSOLD','REJECTED','REMOVED','ARCHIVED');
create type public.auction_status as enum ('SCHEDULED','ACTIVE','AWAITING_PAYMENT','PAYMENT_COMPLETED','FULFILLMENT','COMPLETED','RESOLUTION_REQUIRED','NO_SALE','CANCELLED');
create type public.buy_now_policy as enum ('UNTIL_FIRST_BID','UNTIL_RESERVE_MET','UNTIL_AUCTION_END');
create type public.order_status as enum ('PENDING_PAYMENT','PAID','PREPARING','SHIPPED','DELIVERED','COMPLETED','CANCELLED','PAYMENT_EXPIRED','DISPUTED');
create type public.offer_status as enum ('PENDING','ACCEPTED','DECLINED','COUNTERED','EXPIRED','WITHDRAWN','CONVERTED_TO_ORDER');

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
  check ((buy_now_policy = 'UNTIL_RESERVE_MET' and reserve_price_minor is not null) or buy_now_policy is distinct from 'UNTIL_RESERVE_MET')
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
create unique index one_order_per_auction on public.orders(auction_id) where auction_id is not null;

create table public.offers (
  id uuid primary key default gen_random_uuid(),
  listing_id uuid not null references public.listings(id),
  buyer_id uuid not null references public.profiles(id),
  seller_id uuid not null references public.profiles(id),
  amount_minor bigint not null check (amount_minor > 0),
  status public.offer_status not null default 'PENDING',
  expires_at timestamptz not null,
  created_at timestamptz not null default now()
);
create index offers_listing_buyer_idx on public.offers(listing_id,buyer_id,created_at desc);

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
  if v_auction.ends_at - v_now <= interval '120 seconds' then
    v_new_end := v_auction.ends_at + interval '120 seconds';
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
  select * into v_l from public.listings where id=v_a.listing_id;
  if v_l.seller_id=v_user then raise exception 'You cannot buy your own listing'; end if;
  if v_a.status <> 'ACTIVE' or v_now >= v_a.ends_at then raise exception 'Buy Now is no longer available'; end if;
  if v_a.buy_now_price_minor is null or v_a.buy_now_policy is null then raise exception 'Buy Now is not enabled'; end if;
  if v_a.buy_now_policy='UNTIL_FIRST_BID' and v_a.bid_count>0 then raise exception 'Buy Now ended after the first bid'; end if;
  if v_a.buy_now_policy='UNTIL_RESERVE_MET' and v_a.reserve_met_at is not null then raise exception 'Buy Now ended because the reserve was met'; end if;
  insert into public.orders(listing_id,auction_id,buyer_id,seller_id,item_subtotal_minor,payment_due_at)
  values(v_l.id,v_a.id,v_user,v_l.seller_id,v_a.buy_now_price_minor,v_now+interval '24 hours')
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
alter table public.watchlists enable row level security;
alter table public.listing_questions enable row level security;
alter table public.listing_answers enable row level security;
alter table public.conversations enable row level security;
alter table public.conversation_members enable row level security;
alter table public.messages enable row level security;
alter table public.notifications enable row level security;
alter table public.idempotency_records enable row level security;

create policy "Public can read active categories" on public.categories for select using (is_active=true);
create policy "Public can read published listings" on public.listings for select using (status in ('ACTIVE','SCHEDULED','ENDED','SOLD','UNSOLD'));
create policy "Owners can read all own listings" on public.listings for select to authenticated using (seller_id=auth.uid());
create policy "Owners can create draft listings" on public.listings for insert to authenticated with check (seller_id=auth.uid() and status='DRAFT');
create policy "Owners can update own drafts" on public.listings for update to authenticated using (seller_id=auth.uid() and status in ('DRAFT','PENDING_REVIEW')) with check (seller_id=auth.uid() and status in ('DRAFT','PENDING_REVIEW'));
create policy "Public can read listing images" on public.listing_images for select using (exists(select 1 from public.listings l where l.id=listing_id and l.status in ('ACTIVE','SCHEDULED','ENDED','SOLD','UNSOLD')));
create policy "Users can read public seller profiles" on public.seller_profiles for select using (true);
create policy "Users can manage own seller profile" on public.seller_profiles for all to authenticated using (user_id=auth.uid()) with check (user_id=auth.uid());
revoke select on public.profiles from anon,authenticated;
grant select(id,display_name,username,avatar_path,account_status,created_at) on public.profiles to anon,authenticated;
create policy "Users update own profile" on public.profiles for update to authenticated using (id=auth.uid()) with check (id=auth.uid());
revoke select on public.auctions from anon,authenticated;
grant select(id,listing_id,status,starting_price_minor,current_price_minor,min_increment_minor,buy_now_price_minor,buy_now_policy,starts_at,ends_at,bid_count,bidder_count,extension_count,version,created_at,updated_at) on public.auctions to anon,authenticated;
revoke select on public.bids from anon,authenticated;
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

revoke insert,update,delete on public.bids from anon,authenticated;
revoke insert,update,delete on public.auctions from anon,authenticated;
revoke insert,update,delete on public.auction_events from anon,authenticated;
revoke all on function public.place_bid(uuid,bigint,uuid) from public;
grant execute on function public.place_bid(uuid,bigint,uuid) to authenticated;
revoke all on function public.buy_now(uuid,uuid) from public;
grant execute on function public.buy_now(uuid,uuid) to authenticated;


create or replace function public.create_listing_with_auction(p_listing jsonb,p_auction jsonb default '{}'::jsonb)
returns jsonb language plpgsql security definer set search_path=public
as $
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
  if v_type='AUCTION_WITH_BUY_NOW' and coalesce((p_auction->>'buy_now_price_minor')::bigint,0)<=0 then raise exception 'Enter a Buy Now price'; end if;
  if v_type='AUCTION' and p_auction ? 'buy_now_policy' then raise exception 'Buy Now is not enabled for this listing'; end if;

  v_status := 'PENDING_REVIEW';
  v_auction_status := 'SCHEDULED';
  insert into public.listings(id,seller_id,category_id,listing_type,status,title,slug,description,condition,quantity,location_city,location_region,shipping_details)
  values(v_listing_id,v_user,v_category,v_type,v_status,p_listing->>'title',v_slug,p_listing->>'description',v_condition,coalesce((p_listing->>'quantity')::int,1),p_listing->>'location_city',p_listing->>'location_region',p_listing->>'shipping_details');
  insert into public.auctions(listing_id,status,starting_price_minor,current_price_minor,min_increment_minor,reserve_price_minor,buy_now_price_minor,buy_now_policy,starts_at,ends_at)
  values(v_listing_id,v_auction_status,(p_auction->>'starting_price_minor')::bigint,(p_auction->>'starting_price_minor')::bigint,(p_auction->>'min_increment_minor')::bigint,nullif(p_auction->>'reserve_price_minor','')::bigint,nullif(p_auction->>'buy_now_price_minor','')::bigint,nullif(p_auction->>'buy_now_policy','')::public.buy_now_policy,v_starts,v_ends)
  returning id into v_auction_id;
  return jsonb_build_object('listing_id',v_listing_id,'auction_id',v_auction_id,'slug',v_slug,'status',v_status);
end;
$;
revoke all on function public.create_listing_with_auction(jsonb,jsonb) from public;
grant execute on function public.create_listing_with_auction(jsonb,jsonb) to authenticated;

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
