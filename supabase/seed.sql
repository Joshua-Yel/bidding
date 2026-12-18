insert into public.categories(name,slug,sort_order) values
('Electronics','electronics',1),
('Fashion','fashion',2),
('Home & Living','home-living',3),
('Collectibles & Hobbies','collectibles-hobbies',4),
('Sports & Outdoors','sports-outdoors',5),
('Automotive & Mobility','automotive-mobility',6),
('Books, Media & Learning','books-media-learning',7),
('Business & Industrial','business-industrial',8),
('Beauty & Personal Care','beauty-personal-care',9),
('Baby, Kids & Family','baby-kids-family',10),
('Pet Supplies','pet-supplies',11),
('Other Permitted Items','other-permitted-items',12)
on conflict(slug) do nothing;


with roots as (select id,slug from public.categories)
insert into public.categories(parent_id,name,slug,sort_order)
select roots.id, child.name, child.slug, child.sort_order
from (values
 ('electronics','Phones & Tablets','phones-tablets',1),
 ('electronics','Computers & Laptops','computers-laptops',2),
 ('electronics','Audio & Headphones','audio-headphones',3),
 ('electronics','Cameras & Photography','cameras-photography',4),
 ('electronics','Gaming','gaming',5),
 ('fashion','Clothing','clothing',1),
 ('fashion','Shoes & Footwear','shoes-footwear',2),
 ('fashion','Bags & Accessories','bags-accessories',3),
 ('fashion','Watches & Jewelry','watches-jewelry',4),
 ('home-living','Furniture','furniture',1),
 ('home-living','Appliances','appliances',2),
 ('home-living','Kitchen & Dining','kitchen-dining',3),
 ('home-living','Home Decor','home-decor',4),
 ('collectibles-hobbies','Trading Cards','trading-cards',1),
 ('collectibles-hobbies','Toys & Figures','toys-figures',2),
 ('collectibles-hobbies','Coins & Stamps','coins-stamps',3),
 ('collectibles-hobbies','Art & Memorabilia','art-memorabilia',4),
 ('sports-outdoors','Fitness Equipment','fitness-equipment',1),
 ('sports-outdoors','Camping & Outdoors','camping-outdoors',2),
 ('automotive-mobility','Cars & Motorcycles','cars-motorcycles',1),
 ('automotive-mobility','Parts & Accessories','vehicle-parts-accessories',2),
 ('books-media-learning','Books','books',1),
 ('books-media-learning','Musical Instruments','musical-instruments',2),
 ('business-industrial','Tools & Equipment','tools-equipment',1),
 ('business-industrial','Office Equipment','office-equipment',2)
) as child(parent_slug,name,slug,sort_order)
join roots on roots.slug=child.parent_slug
on conflict(slug) do nothing;

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('listing-images','listing-images',true,8388608,array['image/jpeg','image/png','image/webp'])
on conflict(id) do nothing;
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('private-dispute-evidence','private-dispute-evidence',false,10485760,array['image/jpeg','image/png','image/webp','application/pdf'])
on conflict(id) do nothing;
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('private-verification','private-verification',false,10485760,array['image/jpeg','image/png','application/pdf'])
on conflict(id) do nothing;

create policy "Public listing images are readable" on storage.objects for select using (bucket_id='listing-images');
create policy "Authenticated users upload listing images" on storage.objects for insert to authenticated with check (bucket_id='listing-images' and (storage.foldername(name))[1]=auth.uid()::text);
create policy "Users manage own listing images" on storage.objects for delete to authenticated using (bucket_id='listing-images' and (storage.foldername(name))[1]=auth.uid()::text);
create policy "Users read own verification files" on storage.objects for select to authenticated using (bucket_id='private-verification' and (storage.foldername(name))[1]=auth.uid()::text);
create policy "Users upload own verification files" on storage.objects for insert to authenticated with check (bucket_id='private-verification' and (storage.foldername(name))[1]=auth.uid()::text);

create policy "Users read own dispute evidence files" on storage.objects for select to authenticated using (bucket_id='private-dispute-evidence' and (storage.foldername(name))[1]=auth.uid()::text);
create policy "Users upload own dispute evidence files" on storage.objects for insert to authenticated with check (bucket_id='private-dispute-evidence' and (storage.foldername(name))[1]=auth.uid()::text);
