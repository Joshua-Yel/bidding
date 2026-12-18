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

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('listing-images','listing-images',true,8388608,array['image/jpeg','image/png','image/webp'])
on conflict(id) do nothing;
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('private-verification','private-verification',false,10485760,array['image/jpeg','image/png','application/pdf'])
on conflict(id) do nothing;

create policy "Public listing images are readable" on storage.objects for select using (bucket_id='listing-images');
create policy "Authenticated users upload listing images" on storage.objects for insert to authenticated with check (bucket_id='listing-images' and (storage.foldername(name))[1]=auth.uid()::text);
create policy "Users manage own listing images" on storage.objects for delete to authenticated using (bucket_id='listing-images' and (storage.foldername(name))[1]=auth.uid()::text);
create policy "Users read own verification files" on storage.objects for select to authenticated using (bucket_id='private-verification' and (storage.foldername(name))[1]=auth.uid()::text);
create policy "Users upload own verification files" on storage.objects for insert to authenticated with check (bucket_id='private-verification' and (storage.foldername(name))[1]=auth.uid()::text);
