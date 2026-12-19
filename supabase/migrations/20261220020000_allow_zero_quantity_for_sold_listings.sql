-- Sold fixed-price listings can have no remaining sellable inventory.
-- Keep zero quantity restricted to SOLD so active/draft listings cannot be empty.
alter table public.listings
  drop constraint if exists listings_quantity_check;

alter table public.listings
  add constraint listings_quantity_check
  check (quantity >= 0 and (quantity > 0 or status = 'SOLD'));
