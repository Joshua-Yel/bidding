# Philippine Bidding Platform

A Philippine auction-first marketplace for individuals and businesses to list permitted products through timed auctions or fixed-price purchase. Buyers can bid, use seller-configured Buy Now, make offers on fixed-price listings, message sellers, and track orders.

The temporary “BID.” wordmark and visual tokens are placeholders. The PRD explicitly leaves the consumer brand name and final visual identity open.

## Product identity
The PRD defines the product personality and suggested tagline (“Buy. Bid. Win.”), but does not specify exact color values or typefaces. The current restrained warm-neutral palette and clay accent are temporary implementation tokens, not approved brand colors. Replace them when the final visual identity is decided.

## Stack
- Next.js App Router, TypeScript
- Tailwind CSS v4 and custom CSS components
- Supabase Auth, PostgreSQL, RLS, Storage and Realtime
- PostgreSQL RPC functions for bids, Buy Now, purchases, offers, settlement and non-payment resolution
- Supabase Edge Function for scheduled auction processing
- Vercel deployment target

## Local development
1. Install Node.js 20.9+.
2. Copy `.env.example` to `.env.local` and use the project URL and publishable key already populated in `.env.example`.
3. Install dependencies with `npm install`.
4. Run `npm run dev`.

Without Supabase credentials, public pages use clearly identified local demonstration data. Authentication and transactional actions require a configured Supabase project.

## Supabase setup
1. The `bidding` Supabase project is already connected and the migrations (schema, categories/storage setup, and security hardening) have been applied.
2. For a fresh clone, link the CLI: `supabase link --project-ref rjealsymrvynzejhdezp`, then run `supabase db push` to apply the tracked migrations.
3. Configure email authentication and redirect URLs in Supabase Auth.
4. Deploy the scheduled worker: `supabase functions deploy process-auctions`.
5. Set function secrets:
   - `supabase secrets set AUCTION_CRON_SECRET=<long-random-secret>`
   - Supabase supplies `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` to deployed Edge Functions.
6. Invoke `process-auctions` from Supabase Cron or an external scheduler at least once per minute with the header `x-auction-cron-secret: <secret>`.
7. Copy `.env.example` to `.env.local` (it contains the actual project URL and publishable key) and add the same two variables to your Vercel project.
8. To access listing moderation, set the administrator user's Supabase Auth **app_metadata** role to `admin`. Do not use user-editable `user_metadata` for admin authorization.

The worker activates scheduled auctions, settles expired auctions, and releases expired fixed-price inventory reservations.

## Important security rules
- Never put a Supabase service-role key in browser code.
- Do not write bids or auction prices directly from the client.
- The `place_bid`, `buy_now`, purchase, offer and settlement RPC functions are the supported transaction entry points.
- Reserve prices and bidder identities are not exposed in public auction projections.
- Private verification and dispute evidence must remain in private Storage buckets.
- Payment status must only be changed by trusted provider webhook processing; a browser redirect is not proof of payment.

## Current implementation boundaries
- Payment provider, authenticated webhooks, refunds, seller payouts, fee collection and escrow-like handling are not integrated. Order creation exists, but an order is not considered paid.
- Seller verification tiers and phone verification are not fully implemented.
- Notifications, reviews, disputes UI, reporting workflows, rate limits, fraud controls, audit dashboards and production monitoring remain incomplete.
- The 24-hour payment deadline, 24-hour successor response deadline, 48-hour offer expiry, 120-second anti-sniping window and 120-second extension are configurable proposed defaults, not final approved policy.
- The exact platform bid-increment floor is configurable in `platform_settings`; the initial seed value is ₱10.
- The database schema and initial category/storage setup have been applied to the `bidding` Supabase project. Payment provider integration is still outstanding.

## Verification
GitHub Actions runs TypeScript checks, ESLint and a production Next.js build on each push. The live database migrations have been applied and verified. Responsive visual QA still needs to be run in a browser; the Supabase linter also reports remaining performance warnings that should be reviewed before production.
