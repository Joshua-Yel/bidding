# Changelog

## Phase 0 — UI audit
- Added `docs/UI_AUDIT.md` with the 30-route inventory, homepage sample-data findings, canonical listing/auction/order enum values, notification guest behaviour, and missing admin-listings navigation.
- No application code, database migrations, middleware, or payment files changed in this phase.

## Phase 1 — Design foundation
- Added BID. colour tokens in Tailwind `@theme`, including accessible muted text and danger/info pairs.
- Switched the app shell to Inter via `next/font/google`; removed the CSS Google Fonts import and legacy serif/Plus Jakarta font declarations.
- Mapped legacy stylesheet hex colours to the design tokens; all colour literals outside the `@theme` definitions have been removed from `globals.css`.
- Darkened muted text to `#626A78` after measuring the original `#6B7280` at 4.43:1 on the canvas; the replacement measures 5.00:1.
- Added the initial shared primitive set in `src/components/ui` and documented usage in `docs/DESIGN.md`.
- Legacy page-specific CSS remains in place while remaining routes are migrated; the stylesheet is not yet at its final minimal form.

## Phase 2 — Primitives and app shell
- Added the approved Radix packages and shared UI primitives.
- Rebuilt the header with Radix dropdown and mobile dialog navigation; added admin listings navigation and a signed-in footer.
- Added branded not-found/error pages and route loading skeletons.
- Preserved middleware and existing header Supabase notification/auth queries.

## Phase 3 — Page migration
- Updated homepage imagery/CTA consistency, auction listing layout, seller listing stats/tabs, seller listing bid activity, account and seller order summaries, offer status labels, notifications, messaging context, auth forms, and help/how-it-works/policies layouts.
- Added an admin listing rejection-reason dialog without changing the existing `admin_review_listing` RPC signature or arguments. The reason is UI-only and is not persisted by the current RPC.
- Remaining page migrations and full acceptance checks are still in progress; do not merge until all required checks and route/screenshot reviews pass.

## 2026-12-21 — Seller demo inventory and auction duration

- Migrated 10 sample listings into the Supabase seller account for `jutribiana@gmail.com`.
- Imported listings are `PENDING_REVIEW`; auction records are `SCHEDULED`. No sample bids, orders, or reviews were fabricated.
- Image references remain external URLs in `listing_images.storage_path`; UI now supports external URLs and Supabase Storage paths. Image files have not been copied into Storage.
- Added custom auction durations from 1 to 720 whole hours.
- Fixed the desktop account dropdown by removing conflicting absolute/fixed positioning and allowing Radix to position its portal; the navigation remains hidden only at the mobile breakpoint.
