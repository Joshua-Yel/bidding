# Auction worker operations

The `process-auctions` Supabase Edge Function performs recurring marketplace lifecycle work:

- Activates auctions whose scheduled start time has arrived.
- Releases expired inventory reservations.
- Expires marketplace offers.
- Settles active auctions whose end time has passed.

## Current deployment

The function is deployed to the production Supabase project:

`https://rjealsymrvynzejhdezp.supabase.co/functions/v1/process-auctions`

JWT verification is disabled because the worker authenticates with its own shared secret header. The function rejects requests unless the `x-auction-cron-secret` header matches the server-side `AUCTION_CRON_SECRET`.

## Enable the schedule

1. In Supabase Dashboard, open the `philippine-bidding` project.
2. Go to **Edge Functions → Secrets**.
3. Add `AUCTION_CRON_SECRET` with a long, randomly generated value. Do not commit it or paste it into chat.
4. In GitHub repository settings, open **Secrets and variables → Actions → New repository secret**.
5. Add a secret named `AUCTION_CRON_SECRET` using the exact same value.
6. Open **Actions → Auction worker** and run **Run workflow** once to verify the integration.

The workflow then invokes the worker every five minutes. GitHub scheduled workflows are best-effort, not a precise timer; auction state transitions remain guarded by database RPCs and timestamps. If the secret is not configured, the workflow logs a warning and skips execution.

## Operational checks

- A successful invocation returns activation, reservation-release, offer-expiry, and settlement counts.
- A settlement failure returns HTTP 500 so the GitHub Actions run is visibly failed; inspect the response/logs and retry after resolving the cause.
- Keep the secret identical in Supabase and GitHub. Rotate it in both places if exposed.
- Never use the service-role key as the worker secret. The service-role key remains a Supabase-managed function environment variable and is not placed in GitHub.

## Current limitation

The schedule is not active until the two secrets above are configured. The function is deployed and rejects unauthenticated calls, but no scheduled invocation can authenticate before setup.
