-- Seller workspace actions and private image visibility.
-- Drop/recreate keeps this migration safe when its schema was previously applied
-- manually but its version was not recorded in supabase_migrations.schema_migrations.
drop policy if exists "Owners can read their listing images" on public.listing_images;
create policy "Owners can read their listing images" on public.listing_images for select to authenticated
using (exists(select 1 from public.listings l where l.id=listing_id and l.seller_id=auth.uid()));

create or replace function public.attach_listing_image(p_listing_id uuid,p_storage_path text,p_alt_text text,p_sort_order int)
returns uuid language plpgsql security definer set search_path=public
as $$
declare v_user uuid:=auth.uid(); v_image uuid;
begin
 if v_user is null then raise exception 'Authentication required'; end if;
 if split_part(p_storage_path,'/',1)<>v_user::text then raise exception 'Invalid image path'; end if;
 if not exists(select 1 from public.listings where id=p_listing_id and seller_id=v_user and status in ('DRAFT','PENDING_REVIEW')) then raise exception 'Listing not found or unavailable'; end if;
 if (select count(*) from public.listing_images where listing_id=p_listing_id)>=8 then raise exception 'A listing can have at most 8 photos'; end if;
 insert into public.listing_images(listing_id,storage_path,alt_text,sort_order) values(p_listing_id,p_storage_path,p_alt_text,greatest(0,least(p_sort_order,7))) returning id into v_image;
 return v_image;
end; $$;
revoke all on function public.attach_listing_image(uuid,text,text,int) from public;
grant execute on function public.attach_listing_image(uuid,text,text,int) to authenticated;

create or replace function public.save_listing_draft(p_listing jsonb,p_auction jsonb default '{}'::jsonb)
returns jsonb language plpgsql security definer set search_path=public
as $$
declare v_user uuid:=auth.uid(); v_id uuid:=gen_random_uuid(); v_slug text; v_type public.listing_type; v_condition public.listing_condition; v_category uuid; v_starts timestamptz; v_ends timestamptz; v_auction_id uuid;
begin
 if v_user is null then raise exception 'Authentication required'; end if;
 v_type:=(p_listing->>'listing_type')::public.listing_type; v_condition:=(p_listing->>'condition')::public.listing_condition; v_category:=nullif(p_listing->>'category_id','')::uuid;
 if v_category is null or not exists(select 1 from public.categories where id=v_category and is_active) then raise exception 'Choose a valid category'; end if;
 if length(coalesce(p_listing->>'title','')) not between 8 and 140 then raise exception 'Title must be between 8 and 140 characters'; end if;
 if length(coalesce(p_listing->>'description','')) not between 20 and 10000 then raise exception 'Description must be between 20 and 10000 characters'; end if;
 if coalesce(p_listing->>'location_city','')='' or coalesce(p_listing->>'shipping_details','')='' then raise exception 'Location and shipping details are required'; end if;
 if v_type='FIXED_PRICE' and coalesce((p_listing->>'fixed_price_minor')::bigint,0)<=0 then raise exception 'Enter a valid fixed price'; end if;
 v_slug:=trim(both '-' from regexp_replace(lower(p_listing->>'title'),'[^a-z0-9]+','-','g'))||'-'||substr(v_id::text,1,8);
 insert into public.seller_profiles(user_id) values(v_user) on conflict(user_id) do nothing;
 insert into public.listings(id,seller_id,category_id,listing_type,status,title,slug,description,condition,quantity,location_city,shipping_details,fixed_price_minor,offer_enabled)
 values(v_id,v_user,v_category,v_type,'DRAFT',p_listing->>'title',v_slug,p_listing->>'description',v_condition,1,p_listing->>'location_city',p_listing->>'shipping_details',nullif(p_listing->>'fixed_price_minor','')::bigint,coalesce((p_listing->>'offer_enabled')::boolean,false));
 if v_type<>'FIXED_PRICE' then
  v_starts:=coalesce(nullif(p_auction->>'starts_at','')::timestamptz,clock_timestamp()); v_ends:=coalesce(nullif(p_auction->>'ends_at','')::timestamptz,v_starts+interval '24 hours');
  if v_ends<=v_starts then v_ends:=v_starts+interval '24 hours'; end if;
  insert into public.auctions(listing_id,status,starting_price_minor,current_price_minor,min_increment_minor,reserve_price_minor,starts_at,ends_at)
  values(v_id,'SCHEDULED',greatest(1,coalesce(nullif(p_auction->>'starting_price_minor','')::bigint,100)),greatest(1,coalesce(nullif(p_auction->>'starting_price_minor','')::bigint,100)),greatest(1,coalesce(nullif(p_auction->>'min_increment_minor','')::bigint,100)),nullif(p_auction->>'reserve_price_minor','')::bigint,v_starts,v_ends) returning id into v_auction_id;
 end if;
 return jsonb_build_object('listing_id',v_id,'auction_id',v_auction_id,'slug',v_slug,'status','DRAFT');
end; $$;
revoke all on function public.save_listing_draft(jsonb,jsonb) from public;
grant execute on function public.save_listing_draft(jsonb,jsonb) to authenticated;

create or replace function public.seller_withdraw_listing(p_listing_id uuid) returns void language plpgsql security definer set search_path=public as $$
begin
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 update public.listings set status='DRAFT',updated_at=now() where id=p_listing_id and seller_id=auth.uid() and status='PENDING_REVIEW';
 if not found then raise exception 'Only your pending listings can be withdrawn'; end if;
end; $$;
revoke all on function public.seller_withdraw_listing(uuid) from public;
grant execute on function public.seller_withdraw_listing(uuid) to authenticated;

create or replace function public.seller_delete_draft(p_listing_id uuid) returns void language plpgsql security definer set search_path=public as $$
begin
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 delete from public.auctions a using public.listings l where a.listing_id=l.id and l.id=p_listing_id and l.seller_id=auth.uid() and l.status='DRAFT';
 delete from public.listings where id=p_listing_id and seller_id=auth.uid() and status='DRAFT';
 if not found then raise exception 'Only your drafts can be deleted'; end if;
end; $$;
revoke all on function public.seller_delete_draft(uuid) from public;
grant execute on function public.seller_delete_draft(uuid) to authenticated;

create or replace function public.seller_duplicate_listing(p_listing_id uuid) returns uuid language plpgsql security definer set search_path=public as $$
declare v_user uuid:=auth.uid(); v_new uuid:=gen_random_uuid(); v_old public.listings%rowtype; v_slug text; v_a public.auctions%rowtype;
begin
 select * into v_old from public.listings where id=p_listing_id and seller_id=v_user;
 if not found then raise exception 'Listing not found'; end if;
 v_slug:=trim(both '-' from regexp_replace(lower(v_old.title),'[^a-z0-9]+','-','g'))||'-'||substr(v_new::text,1,8);
 insert into public.listings(id,seller_id,category_id,listing_type,status,title,slug,description,condition,quantity,location_city,location_region,shipping_details,fixed_price_minor,offer_enabled)
 values(v_new,v_user,v_old.category_id,v_old.listing_type,'DRAFT',v_old.title,v_slug,v_old.description,v_old.condition,v_old.quantity,v_old.location_city,v_old.location_region,v_old.shipping_details,v_old.fixed_price_minor,v_old.offer_enabled);
 insert into public.listing_images(listing_id,storage_path,alt_text,sort_order) select v_new,storage_path,alt_text,sort_order from public.listing_images where listing_id=p_listing_id;
 select * into v_a from public.auctions where listing_id=p_listing_id;
 if found then insert into public.auctions(listing_id,status,starting_price_minor,current_price_minor,min_increment_minor,reserve_price_minor,buy_now_price_minor,buy_now_policy,starts_at,ends_at)
 values(v_new,'SCHEDULED',v_a.starting_price_minor,v_a.starting_price_minor,v_a.min_increment_minor,v_a.reserve_price_minor,v_a.buy_now_price_minor,v_a.buy_now_policy,now(),now()+greatest(interval '6 hours',v_a.ends_at-v_a.starts_at)); end if;
 return v_new;
end; $$;
revoke all on function public.seller_duplicate_listing(uuid) from public;
grant execute on function public.seller_duplicate_listing(uuid) to authenticated;


create or replace function public.seller_submit_draft(p_listing_id uuid)
returns void language plpgsql security definer set search_path=public as $$
declare v_user uuid:=auth.uid(); v_listing public.listings%rowtype;
begin
 if v_user is null then raise exception 'Authentication required'; end if;
 select * into v_listing from public.listings where id=p_listing_id and seller_id=v_user and status='DRAFT' for update;
 if not found then raise exception 'Only your drafts can be submitted'; end if;
 if not exists(select 1 from public.listing_images where listing_id=p_listing_id) then raise exception 'Add at least one photo before submitting'; end if;
 if v_listing.listing_type<>'FIXED_PRICE' then
  update public.auctions set starts_at=now(),ends_at=now()+greatest(interval '6 hours',ends_at-starts_at),status='SCHEDULED',updated_at=now() where listing_id=p_listing_id;
  if not found then raise exception 'Auction settings are missing from this draft'; end if;
 end if;
 update public.listings set status='PENDING_REVIEW',updated_at=now() where id=p_listing_id;
end; $$;
revoke all on function public.seller_submit_draft(uuid) from public;
grant execute on function public.seller_submit_draft(uuid) to authenticated;
