-- Seller workspace SECURITY DEFINER RPCs require an authenticated caller.
-- The functions perform their own auth.uid() and ownership checks, but exposing
-- them to anon unnecessarily expands the public RPC surface.
revoke all on function public.attach_listing_image(uuid, text, text, integer) from anon;
revoke all on function public.save_listing_draft(jsonb, jsonb) from anon;
revoke all on function public.seller_withdraw_listing(uuid) from anon;
revoke all on function public.seller_delete_draft(uuid) from anon;
revoke all on function public.seller_duplicate_listing(uuid) from anon;
revoke all on function public.seller_submit_draft(uuid) from anon;
