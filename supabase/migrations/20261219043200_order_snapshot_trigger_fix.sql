-- The order snapshot references orders(id), so it must be written after
-- the order row exists. Keep currency normalization in a separate BEFORE trigger.
create or replace function public.set_order_currency()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  new.currency := 'PHP';
  return new;
end;
$$;

create or replace function public.capture_order_listing_snapshot()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_listing public.listings%rowtype;
begin
  select * into v_listing
  from public.listings
  where id = new.listing_id;

  if not found then
    raise exception 'Listing not found while capturing order snapshot';
  end if;

  insert into public.listing_snapshots(order_id, listing_id, snapshot)
  values (
    new.id,
    new.listing_id,
    jsonb_build_object(
      'title', v_listing.title,
      'slug', v_listing.slug,
      'description', v_listing.description,
      'condition', v_listing.condition,
      'category_id', v_listing.category_id,
      'seller_id', v_listing.seller_id,
      'location_city', v_listing.location_city,
      'shipping_details', v_listing.shipping_details,
      'captured_at', clock_timestamp()
    )
  );

  return new;
end;
$$;

drop trigger if exists orders_capture_listing_snapshot on public.orders;
drop trigger if exists orders_set_currency on public.orders;

create trigger orders_set_currency
before insert on public.orders
for each row execute function public.set_order_currency();

create trigger orders_capture_listing_snapshot
after insert on public.orders
for each row execute function public.capture_order_listing_snapshot();

revoke all on function public.set_order_currency() from public;
revoke all on function public.capture_order_listing_snapshot() from public;
