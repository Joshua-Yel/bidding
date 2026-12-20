-- Restore seller visibility of bids on their own listings and make auction outcomes reachable.
DROP POLICY IF EXISTS "Sellers can read bids on their listings" ON public.bids;
CREATE POLICY "Sellers can read bids on their listings"
ON public.bids FOR SELECT TO authenticated
USING (
  EXISTS (
    SELECT 1
    FROM public.auctions a
    JOIN public.listings l ON l.id = a.listing_id
    WHERE a.id = bids.auction_id
      AND l.seller_id = (SELECT auth.uid())
  )
);

-- Durable in-app notifications for core marketplace events.
alter table public.notifications
  add column if not exists action_url text,
  add column if not exists metadata jsonb not null default '{}'::jsonb;

-- Notifications are immutable to clients except for their read timestamp.
revoke all on table public.notifications from anon, authenticated;
grant select on table public.notifications to authenticated;
grant update (read_at) on table public.notifications to authenticated;

drop policy if exists "Users read own notifications" on public.notifications;
create policy "Users read own notifications"
  on public.notifications for select to authenticated
  using (user_id = (select auth.uid()));

drop policy if exists "Users update own notifications" on public.notifications;
create policy "Users mark own notifications read"
  on public.notifications for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

create index if not exists notifications_user_created_idx
  on public.notifications(user_id, created_at desc);
create index if not exists notifications_user_unread_idx
  on public.notifications(user_id, created_at desc)
  where read_at is null;

create or replace function public.create_marketplace_notification(
  p_user_id uuid,
  p_type text,
  p_title text,
  p_body text,
  p_action_url text,
  p_metadata jsonb default '{}'::jsonb
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if p_user_id is null then return; end if;
  insert into public.notifications(user_id, type, title, body, action_url, metadata)
  values (p_user_id, p_type, left(p_title, 160), left(p_body, 500), p_action_url, coalesce(p_metadata, '{}'::jsonb));
end;
$$;
revoke all on function public.create_marketplace_notification(uuid,text,text,text,text,jsonb) from public, anon, authenticated;
grant execute on function public.create_marketplace_notification(uuid,text,text,text,text,jsonb) to service_role;

create or replace function public.notify_marketplace_event()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_new jsonb := to_jsonb(new);
  v_old jsonb := case when tg_op = 'UPDATE' then to_jsonb(old) else '{}'::jsonb end;
  v_listing_id uuid;
  v_auction_id uuid;
  v_seller_id uuid;
  v_buyer_id uuid;
  v_title text;
  v_slug text;
  v_status text;
  v_previous_bidder uuid;
  v_conversation_id uuid;
  v_recipient uuid;
  v_sender uuid;
  v_event_type text;
begin
  if tg_table_name = 'bids' and tg_op = 'INSERT' then
    v_auction_id := (v_new->>'auction_id')::uuid;
    select a.listing_id, l.seller_id, l.title, l.slug
      into v_listing_id, v_seller_id, v_title, v_slug
    from public.auctions a join public.listings l on l.id = a.listing_id
    where a.id = v_auction_id;

    select b.bidder_id into v_previous_bidder
    from public.bids b
    where b.auction_id = v_auction_id
      and b.bidder_id <> (v_new->>'bidder_id')::uuid
    order by b.amount_minor desc, b.accepted_at asc
    limit 1;

    if v_previous_bidder is not null then
      perform public.create_marketplace_notification(
        v_previous_bidder, 'OUTBID', 'You have been outbid',
        'Another buyer placed a higher bid on ' || v_title || '.',
        '/auctions/' || v_slug,
        jsonb_build_object('auction_id', v_auction_id, 'listing_id', v_listing_id)
      );
    end if;
    if v_seller_id is not null and v_seller_id <> (v_new->>'bidder_id')::uuid then
      perform public.create_marketplace_notification(
        v_seller_id, 'NEW_BID', 'New bid on your listing',
        'A buyer placed a bid on ' || v_title || '.',
        '/seller/listings/' || v_listing_id::text,
        jsonb_build_object('auction_id', v_auction_id, 'listing_id', v_listing_id)
      );
    end if;
    return new;
  elsif tg_table_name = 'offers' then
    v_listing_id := (v_new->>'listing_id')::uuid;
    select title into v_title from public.listings where id = v_listing_id;
    v_buyer_id := (v_new->>'buyer_id')::uuid;
    v_seller_id := (v_new->>'seller_id')::uuid;
    if tg_op = 'INSERT' then
      perform public.create_marketplace_notification(v_seller_id, 'NEW_OFFER', 'You received an offer',
        'A buyer made an offer on ' || v_title || '.', '/seller/offers',
        jsonb_build_object('offer_id', (v_new->>'id')::uuid, 'listing_id', v_listing_id));
    elsif v_new->>'status' is distinct from v_old->>'status' then
      perform public.create_marketplace_notification(v_buyer_id, 'OFFER_UPDATE', 'Your offer was updated',
        'The seller updated your offer for ' || v_title || '.', '/account/offers',
        jsonb_build_object('offer_id', (v_new->>'id')::uuid, 'listing_id', v_listing_id, 'status', v_new->>'status'));
    end if;
    return new;
  elsif tg_table_name = 'orders' then
    v_listing_id := (v_new->>'listing_id')::uuid;
    select title into v_title from public.listings where id = v_listing_id;
    v_buyer_id := (v_new->>'buyer_id')::uuid;
    v_seller_id := (v_new->>'seller_id')::uuid;
    if tg_op = 'INSERT' then
      perform public.create_marketplace_notification(v_seller_id, 'NEW_ORDER', 'You have a new order',
        'A buyer placed an order for ' || v_title || '.', '/seller/orders',
        jsonb_build_object('order_id', (v_new->>'id')::uuid, 'listing_id', v_listing_id));
    elsif v_new->>'status' is distinct from v_old->>'status' then
      perform public.create_marketplace_notification(v_buyer_id, 'ORDER_UPDATE', 'Your order was updated',
        'Your order for ' || v_title || ' is now ' || replace(lower(v_new->>'status'), '_', ' ') || '.',
        '/account/orders',
        jsonb_build_object('order_id', (v_new->>'id')::uuid, 'listing_id', v_listing_id, 'status', v_new->>'status'));
      if v_new->>'status' in ('PAID','PAYMENT_EXPIRED','CANCELLED','SHIPPED','DELIVERED','COMPLETED') then
        perform public.create_marketplace_notification(v_seller_id, 'ORDER_UPDATE', 'Order status changed',
          'The order for ' || v_title || ' is now ' || replace(lower(v_new->>'status'), '_', ' ') || '.',
          '/seller/orders',
          jsonb_build_object('order_id', (v_new->>'id')::uuid, 'listing_id', v_listing_id, 'status', v_new->>'status'));
      end if;
    end if;
    return new;
  elsif tg_table_name = 'successor_offers' then
    v_auction_id := (v_new->>'auction_id')::uuid;
    select l.title, l.id into v_title, v_listing_id
    from public.auctions a join public.listings l on l.id = a.listing_id
    where a.id = v_auction_id;
    v_buyer_id := (v_new->>'bidder_id')::uuid;
    if tg_op = 'INSERT' then
      perform public.create_marketplace_notification(v_buyer_id, 'SUCCESSOR_INVITATION', 'You have a second-chance invitation',
        'The seller invited you to purchase ' || v_title || '.', '/account/successor-offers',
        jsonb_build_object('successor_offer_id', (v_new->>'id')::uuid, 'auction_id', v_auction_id));
    elsif v_new->>'status' is distinct from v_old->>'status' then
      select seller_id into v_seller_id from public.listings where id = v_listing_id;
      perform public.create_marketplace_notification(v_seller_id, 'SUCCESSOR_RESPONSE', 'Second-chance invitation updated',
        'The invited bidder responded to the invitation for ' || v_title || '.', '/seller/orders',
        jsonb_build_object('successor_offer_id', (v_new->>'id')::uuid, 'auction_id', v_auction_id, 'status', v_new->>'status'));
    end if;
    return new;
  elsif tg_table_name = 'messages' and tg_op = 'INSERT' then
    v_conversation_id := (v_new->>'conversation_id')::uuid;
    v_sender := (v_new->>'sender_id')::uuid;
    for v_recipient in
      select cm.user_id from public.conversation_members cm
      where cm.conversation_id = v_conversation_id and cm.user_id <> v_sender
    loop
      perform public.create_marketplace_notification(v_recipient, 'NEW_MESSAGE', 'You have a new message',
        'You received a new message in your marketplace conversation.', '/messages',
        jsonb_build_object('conversation_id', v_conversation_id, 'message_id', (v_new->>'id')::uuid));
    end loop;
    return new;
  end if;
  return new;
end;
$$;

revoke all on function public.notify_marketplace_event() from public, anon, authenticated;

drop trigger if exists notify_new_bid on public.bids;
create trigger notify_new_bid after insert on public.bids
for each row execute function public.notify_marketplace_event();

drop trigger if exists notify_offer_changes on public.offers;
create trigger notify_offer_changes after insert or update of status on public.offers
for each row execute function public.notify_marketplace_event();

drop trigger if exists notify_order_changes on public.orders;
create trigger notify_order_changes after insert or update of status on public.orders
for each row execute function public.notify_marketplace_event();

drop trigger if exists notify_successor_offer_changes on public.successor_offers;
create trigger notify_successor_offer_changes after insert or update of status on public.successor_offers
for each row execute function public.notify_marketplace_event();

drop trigger if exists notify_new_message on public.messages;
create trigger notify_new_message after insert on public.messages
for each row execute function public.notify_marketplace_event();

-- Enable scoped Realtime delivery for the authenticated inbox and header badge.
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (
       select 1 from pg_publication_tables
       where pubname = 'supabase_realtime'
         and schemaname = 'public'
         and tablename = 'notifications'
     ) then
    alter publication supabase_realtime add table public.notifications;
  end if;
end;
$$;


CREATE OR REPLACE FUNCTION public.settle_auction(p_auction_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE
  v_settings public.platform_settings%rowtype;
  v_a public.auctions%rowtype;
  v_winner uuid;
  v_amount bigint;
  v_order uuid;
  v_now timestamptz := clock_timestamp();
BEGIN
  IF auth.role() <> 'service_role' THEN RAISE EXCEPTION 'Service role required'; END IF;
  SELECT * INTO v_settings FROM public.platform_settings WHERE id = true;
  SELECT * INTO v_a FROM public.auctions WHERE id = p_auction_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Auction not found'; END IF;
  IF v_a.status <> 'ACTIVE' THEN RETURN jsonb_build_object('settled', true, 'status', v_a.status); END IF;
  IF v_a.ends_at > v_now THEN RETURN jsonb_build_object('settled', false, 'reason', 'NOT_DUE'); END IF;

  SELECT b.bidder_id, b.amount_minor INTO v_winner, v_amount
  FROM public.bids b
  JOIN public.profiles p ON p.id = b.bidder_id AND p.account_status = 'ACTIVE'
  WHERE b.auction_id = p_auction_id
  ORDER BY b.amount_minor DESC, b.accepted_at ASC
  LIMIT 1;

  IF v_winner IS NULL OR (v_a.reserve_price_minor IS NOT NULL AND v_amount < v_a.reserve_price_minor) THEN
    UPDATE public.auctions SET status = 'NO_SALE', version = version + 1, updated_at = v_now WHERE id = p_auction_id;
    UPDATE public.listings SET status = 'UNSOLD', updated_at = v_now WHERE id = v_a.listing_id;
    INSERT INTO public.auction_events(auction_id, event_type, metadata) VALUES (p_auction_id, 'NO_SALE', '{}'::jsonb);
    RETURN jsonb_build_object('settled', true, 'status', 'NO_SALE');
  END IF;

  INSERT INTO public.orders(listing_id, auction_id, buyer_id, seller_id, item_subtotal_minor, payment_due_at)
  SELECT l.id, v_a.id, v_winner, l.seller_id, v_amount,
         v_now + make_interval(hours => v_settings.winner_payment_hours)
  FROM public.listings l WHERE l.id = v_a.listing_id
  RETURNING id INTO v_order;

  UPDATE public.auctions SET status = 'AWAITING_PAYMENT', winner_id = v_winner,
    version = version + 1, updated_at = v_now WHERE id = p_auction_id;
  UPDATE public.listings SET status = 'ENDED', updated_at = v_now WHERE id = v_a.listing_id;

  PERFORM public.create_marketplace_notification(
    v_winner, 'AUCTION_WON', 'You won the auction',
    'You are the winning bidder for this item. Choose shipping or pickup, then complete payment before the deadline.',
    '/account/orders',
    jsonb_build_object('auction_id', p_auction_id, 'order_id', v_order, 'listing_id', v_a.listing_id)
  );

  INSERT INTO public.auction_events(auction_id, event_type, metadata)
  VALUES (p_auction_id, 'WINNER_DECLARED', jsonb_build_object('order_id', v_order));
  RETURN jsonb_build_object('settled', true, 'status', 'AWAITING_PAYMENT', 'orderId', v_order);
END;
$function$;
