# Philippine Bidding Platform

An auction-first marketplace for the Philippines. The temporary “BID.” wordmark and visual tokens are placeholders. The PRD explicitly leaves the consumer brand name and final visual identity open.

## Product identity\nThe PRD defines the product personality and suggested tagline (“Buy. Bid. Win.”), but does not specify exact color values or typefaces. The current restrained warm-neutral palette and clay accent are temporary implementation tokens, not approved brand colors. Replace them when the final visual identity is decided.\n\n## Stack
- Next.js App Router, TypeScript
- Tailwind CSS
- Supabase Auth, PostgreSQL, RLS, Storage and Realtime
- PostgreSQL RPC functions for bids, Buy Now and settlement

## Local development
1. Install Node.js 20.9+.
2. Copy `.env.example` to `.env.local` and add your Supabase project URL and anon key.
3. Install dependencies with `npm install`.
4. Run `npm run dev`.

Without Supabase credentials, public pages use clearly identified local demonstration data. Authentication and transactional actions require a configured Supabase project.

## Supabase setup
Apply migrations in `supabase/migrations` in filename order, then run the seed SQL in `supabase/seed.sql`. Enable Realtime for the public auction projection only after reviewing the migration and RLS policies.

## Current implementation boundaries\n- Payment provider, webhooks, refunds, seller payouts, fee collection and escrow-like handling are not integrated. Order creation is present, but an order is not considered paid.\n- Seller verification tiers and phone verification are not fully implemented.\n- Notifications, reviews, disputes, reporting, rate limits, fraud controls, audit dashboards and production monitoring remain incomplete.\n- The 24-hour payment deadline, 120-second anti-sniping window and offer expiry are proposed defaults and must be configurable/approved before production.\n- The schema has not been applied to a live Supabase project as part of this build.\n\n## Important
- Never put a Supabase service-role key in browser code.
- Do not write bids or auction prices directly from the client.
- The `place_bid` and `buy_now` RPC functions are the only supported transaction entry points.
- Payment provider integration is intentionally not faked. Checkout remains a clearly marked integration boundary until a provider and payout model are selected.
