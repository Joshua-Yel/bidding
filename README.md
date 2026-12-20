# Philippine Bidding Platform

A Philippine auction-first marketplace for individuals and businesses to list permitted products through timed auctions or fixed-price purchase. Buyers can bid, use seller-configured Buy Now, make offers on fixed-price listings, message sellers, pay for orders, and track fulfillment.

The temporary “BID.” wordmark and visual tokens are placeholders. The product name and final visual identity remain open.

## Product identity

Timed auctions are the primary differentiator, with fixed-price listings and negotiated offers as complementary purchase paths. The product personality and suggested tagline (“Buy. Bid. Win.”) are defined in the PRD, but the final brand name, color values, and typefaces have not been approved.

## Stack

- Next.js App Router, TypeScript
- Tailwind CSS v4 and custom CSS components
- Supabase Auth, PostgreSQL, RLS, Storage and Realtime
- PostgreSQL RPC functions for bidding, Buy Now, purchases, offers, settlement, non-payment resolution, fulfillment, and shipping quotes
- Supabase Edge Functions for auction processing and Xendit payment sessions/webhooks
- Xendit hosted checkout (currently configured and tested in test mode)
- Vercel deployment target

## Implemented marketplace capabilities

- Public marketplace listings and timed auctions.
- Immediate or scheduled auction starts.
- Server-authoritative bidding, bid increments, anti-sniping, auction settlement, and seller-selected non-payment outcomes.
- Seller-configurable Buy Now during auctions.
- Fixed-price purchases and Make an Offer negotiation.
- Buyer and seller workspaces, including bid history and seller auction/bid management.
- Private messaging.
- Durable in-app notifications with unread state, notification links, and Realtime updates.
- Xendit hosted payment sessions with authenticated webhook processing and idempotent payment finalization.
- Buyer-selected shipping or pickup, seller-entered shipping quotes, buyer quote acceptance, and combined item-plus-shipping checkout.
- Manual shipment/pickup instructions, tracking details, buyer receipt confirmation, and seller order completion.
- Listing moderation foundations and role-protected administration capabilities.

## Local development

1. Install Node.js 20.9+.
2. Copy .env.example to .env.local and use the project URL and publishable key already populated in .env.example.
3. Install dependencies with npm install.
4. Run npm run dev.

Without Supabase credentials, public pages use clearly identified local demonstration data. Authentication and transactional actions require a configured Supabase project.

## Production architecture and operations

The production Supabase project is rjealsymrvynzejhdezp.

- Apply database changes through tracked SQL migrations. Production migrations are applied and reconciled with the migration history; do not manually re-run already-applied migrations.
- The process-auctions Edge Function activates scheduled auctions, settles expired auctions, releases expired inventory reservations, and expires offers.
- The GitHub Actions Auction worker workflow invokes the worker every five minutes using AUCTION_CRON_SECRET. The same secret must be configured in Supabase Edge Function secrets and GitHub Actions repository secrets.
- The xendit-payments Edge Function creates hosted payment sessions and processes authenticated Xendit webhooks. It uses XENDIT_SECRET_KEY, XENDIT_WEBHOOK_TOKEN, and APP_BASE_URL configured as Supabase function secrets.
- Supabase supplies SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY to deployed Edge Functions. Never expose the service-role key in browser code or commit secrets.
- Configure Supabase Auth email settings and production redirect URLs for the deployed domain.
- To access listing moderation, set the administrator user's Supabase Auth app_metadata role to admin. Do not use user-editable user_metadata for admin authorization.

See docs/auction-worker-operations.md for worker setup and operational checks.

## Important security rules

- Never put a Supabase service-role key in browser code.
- Do not write bids or auction prices directly from the client.
- The place_bid, buy_now, purchase, offer, fulfillment, and settlement RPC functions are the supported transaction entry points.
- Reserve prices and bidder identities are not exposed in public auction projections. Sellers can read bid history only for their own listings.
- Private verification and dispute evidence must remain in private Storage buckets.
- Payment status is changed only by trusted provider webhook processing; a browser redirect is not proof of payment.
- Payment provider metadata and webhook event records are not readable by client roles.
- Keep payment and fulfillment state transitions server-authoritative and idempotent.

## Current implementation boundaries and open policy decisions

The following are not yet complete or have not been approved as final product policy:

- Refunds and chargebacks: no end-to-end refund workflow or customer-facing refund policy.
- Seller payouts and fund holding: no payout integration, escrow, or internal wallet. Do not treat collected funds as seller-available balances.
- Platform fees: commission/fee rates and collection policy remain undecided.
- Disputes and returns: full dispute intake, evidence review, resolution workflow, and return handling remain incomplete.
- Trust and verification: complete seller/phone verification tiers, reviews/ratings, reporting, and fraud/risk tooling remain incomplete.
- Shipping integrations: shipping is currently seller-quoted and manually fulfilled. Courier API integrations and automated rate calculation are not implemented.
- Commercial/legal policy: prohibited-goods enforcement details, buyer/seller protection rules, payout timing, payment-method eligibility, and relevant regulatory review need finalization before public scale.
- Operational monitoring: production alerting, reconciliation reporting, and a complete admin audit/operations dashboard still need work.
- Brand: final product name and visual identity remain open.

Do not silently hard-code undecided commercial policies. Configurable timing defaults and platform settings are implementation defaults, not automatically approved public policy.

## Verification

GitHub Actions runs database lifecycle tests, TypeScript checks, ESLint, and a production Next.js build. The auction lifecycle suite currently contains 141 pgTAP assertions. Production migrations and key integrations have been applied and verified. Responsive visual QA across real mobile and desktop browsers, accessibility review, payment/refund reconciliation, and a full trust-and-safety launch review remain release-readiness work.
