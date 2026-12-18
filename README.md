# Bidwell — Philippine Auction Marketplace

An auction-first marketplace for the Philippines. The consumer brand name is provisional; the PRD leaves final naming open.

## Stack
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

## Important
- Never put a Supabase service-role key in browser code.
- Do not write bids or auction prices directly from the client.
- The `place_bid` and `buy_now` RPC functions are the only supported transaction entry points.
- Payment provider integration is intentionally not faked. Checkout remains a clearly marked integration boundary until a provider and payout model are selected.
