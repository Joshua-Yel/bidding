-- Tighten execution privileges for SECURITY DEFINER functions.
-- Trigger functions are not callable as RPCs; grant only the intended API entry points.
do $$
declare f record;
begin
  for f in
    select p.oid::regprocedure as signature
    from pg_proc p
    join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.prosecdef
  loop
    execute format('revoke all on function %s from public, anon, authenticated', f.signature);
  end loop;
end;
$$;

grant execute on function public.place_bid(uuid,bigint,uuid) to authenticated;
grant execute on function public.buy_now(uuid,uuid) to authenticated;
grant execute on function public.create_listing_with_auction(jsonb,jsonb) to authenticated;
grant execute on function public.attach_listing_image(uuid,text,text) to authenticated;
grant execute on function public.admin_review_listing(uuid,boolean) to authenticated;
grant execute on function public.purchase_fixed_price_listing(uuid,integer,uuid) to authenticated;
grant execute on function public.submit_offer(uuid,bigint,uuid) to authenticated;
grant execute on function public.respond_to_offer(uuid,text,bigint) to authenticated;
grant execute on function public.select_nonpayment_resolution(uuid,text) to authenticated;
grant execute on function public.respond_to_successor_offer(uuid,boolean) to authenticated;
grant execute on function public.start_conversation(uuid) to authenticated;
grant execute on function public.answer_listing_question(uuid,text) to authenticated;

grant execute on function public.get_public_auction(uuid) to anon, authenticated;

grant execute on function public.activate_due_auctions() to service_role;
grant execute on function public.settle_auction(uuid) to service_role;
grant execute on function public.release_expired_inventory_reservations() to service_role;
grant execute on function public.expire_marketplace_offers() to service_role;

-- Ensure the public bid-history projection obeys caller RLS, not view-owner privileges.
drop view if exists public.public_bid_history;
create view public.public_bid_history with (security_invoker=true) as
  select auction_id, amount_minor, accepted_at from public.bids;
grant select on public.public_bid_history to anon, authenticated;
