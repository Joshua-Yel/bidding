-- Prevent restricted or suspended accounts from creating or changing listings.
-- Service-role maintenance and moderation jobs have auth.uid() = NULL and remain
-- able to perform their trusted state transitions.
create or replace function public.guard_listing_account_status()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_actor uuid := auth.uid();
  v_owner uuid;
begin
  if v_actor is null then
    if tg_op = 'DELETE' then return old; end if;
    return new;
  end if;

  if tg_op = 'DELETE' then
    v_owner := old.seller_id;
  else
    v_owner := new.seller_id;
  end if;

  if v_owner <> v_actor and coalesce(auth.jwt()->'app_metadata'->>'role','') <> 'admin' then
    -- Buyer transaction RPCs legitimately adjust inventory or close the
    -- listing after creating the buyer's pending order. Permit only those
    -- state transitions; ordinary seller listing edits remain owner-only.
    if tg_op = 'UPDATE' and (
      exists (
        select 1 from public.orders o
        where o.listing_id = old.id
          and o.buyer_id = v_actor
          and o.status = 'PENDING_PAYMENT'
      )
      or exists (
        select 1 from public.auctions a
        where a.listing_id = old.id
          and a.winner_id = v_actor
          and a.status = 'AWAITING_PAYMENT'
      )
    ) then
      return new;
    end if;

    raise exception 'You can only manage your own listing';
  end if;

  if not exists (
    select 1 from public.profiles
    where id = v_actor and account_status = 'ACTIVE'
  ) then
    raise exception 'Your account is not eligible to manage listings';
  end if;

  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$$;

drop trigger if exists listings_account_status_guard on public.listings;
create trigger listings_account_status_guard
before insert or update or delete on public.listings
for each row execute function public.guard_listing_account_status();

revoke all on function public.guard_listing_account_status() from public;
