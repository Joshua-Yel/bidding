-- Trigger-only SECURITY DEFINER functions must not be callable through PostgREST RPC.
-- PostgreSQL executes trigger functions as part of their owning trigger; these
-- explicit revokes do not affect trigger execution.
revoke all on function public.guard_listing_account_status() from public, anon, authenticated;
revoke all on function public.set_order_currency() from public, anon, authenticated;
