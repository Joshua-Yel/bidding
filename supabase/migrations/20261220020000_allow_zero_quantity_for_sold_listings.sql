-- A listing's remaining inventory reaches zero when its final unit is
-- purchased or reserved. The listing status is then changed to SOLD by the
-- transaction RPC. Keep positive quantity validation in listing creation and
-- editing flows; the database must permit the sold-out state.
alter table public.listings
  drop constraint if exists listings_quantity_check;

alter table public.listings
  add constraint listings_quantity_check check (quantity >= 0);
