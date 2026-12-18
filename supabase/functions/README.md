# Scheduled auction processing

Deploy the `process-auctions` Edge Function. Configure these function secrets:

- `SUPABASE_URL`
- `SUPABASE_SERVICE_ROLE_KEY`
- `AUCTION_CRON_SECRET`

Invoke it from Supabase Cron or an external scheduler at least once per minute with the header:

`x-auction-cron-secret: <AUCTION_CRON_SECRET>`

The function activates scheduled auctions and calls the idempotent settlement RPC for auctions whose deadlines have passed. Do not expose the service-role key or cron secret to the browser.
