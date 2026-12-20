# Auction worker operations

The process-auctions Supabase Edge Function performs recurring marketplace lifecycle work:

- Activates auctions whose scheduled start time has arrived.
- Releases expired inventory reservations.
- Expires marketplace offers.
- Settles active auctions whose end time has passed.

## Current deployment

The function is deployed to the production Supabase project:

https://rjealsymrvynzejhdezp.supabase.co/functions/v1/process-auctions

JWT verification is disabled because the worker authenticates with its own shared-secret header. The function rejects requests unless the x-auction-cron-secret header matches the server-side AUCTION_CRON_SECRET.

The GitHub Actions workflow named Auction worker is configured to invoke the function every five minutes. GitHub scheduled workflows are best-effort, not a precise timer; auction state transitions remain guarded by database RPCs and timestamps.

## Required configuration

The same AUCTION_CRON_SECRET value must exist in both places:

1. Supabase Dashboard → Edge Functions → Secrets.
2. GitHub repository → Settings → Secrets and variables → Actions.

Do not commit the value or paste it into chat. Never use the Supabase service-role key as the worker secret. The service-role key remains a Supabase-managed Edge Function environment variable and is not placed in GitHub.

The worker secret and GitHub Actions secret have been configured for the current production deployment, and a manual worker invocation has been reported successful. If the secret is rotated, update both locations before the next scheduled run.

## Operational checks

- A successful invocation returns activation, reservation-release, offer-expiry, and settlement counts.
- Check GitHub → Actions → Auction worker for scheduled invocation history.
- A settlement failure returns HTTP 500 so the GitHub Actions run is visibly failed; inspect the response/logs and retry after resolving the cause.
- GitHub scheduled runs can be delayed. Do not use the workflow schedule as an exact auction clock; the database timestamps and lifecycle RPCs are authoritative.
- If a scheduled run is skipped or fails, manually dispatch the workflow from the Actions tab after confirming the secret is configured.

## Security

- Keep the secret identical in Supabase and GitHub.
- Rotate it in both places if exposed.
- Never log or disclose the secret.
- Do not place the service-role key in GitHub Actions or client-side application configuration.
