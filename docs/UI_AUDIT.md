# BID. UI audit

**Audit baseline:** `main` at `2a8c70e570344c74fe8ff38e85b8e5fd23855f1d`  
**Branch:** `ui/bid-design-system`  
**Scope:** Read-only inspection of the 30 App Router pages, app shell, middleware, homepage data, and initial schema migration. No application code, business logic, Supabase migrations, or environment files were changed during this phase.

## Route inventory

| # | Route | Role | Current layout | Problems / redesign notes |
|---:|---|---|---|---|
| 1 | `/` | Public | Auction-first hero, featured auction, category rail, ending-soon and fresh listing grids, sell promo. | Featured auction, listing cards, seller ratings/review counts and category counts are sample data. Several homepage chips imply filters/verification not proven by the displayed data. Fashion/Air Jordan image reliability and fallback need attention. Hero/card CTA and card treatments need standardization. |
| 2 | `/sell` | Public / seller entry | Page heading followed by auction and fixed-price option cards. | Two prominent dark CTAs rely on legacy button styling. Notice copy still says payment/payout integration is being finalized, which is stale now that Xendit is integrated. Preserve meaning but correct stale wording carefully. |
| 3 | `/help` | Public | Heading and a single narrow text column with FAQ headings. | No section anchors; legacy serif headings and loose content hierarchy. Some payment wording is stale. |
| 4 | `/login` | Public / auth | Centered single-column form card. | Labels are not associated with input IDs; controls and error message use legacy styles. Keep sign-in and `next` redirect logic unchanged. |
| 5 | `/account` | Buyer / seller | Account overview grid of links to bids, orders, offers, messages, seller workspace and watchlist. | Generic link cards use serif titles; needs shared card/section primitives and a consistent signed-in account shell. |
| 6 | `/search` | Public | Server redirect to `/browse?q=...`. | No independent UI. Preserve route and redirect behaviour. |
| 7 | `/browse` | Public | Heading, filter controls, listing grid, suspense skeleton. | Filters and cards use legacy styling; page needs responsive filter/card layout and shared skeletons. |
| 8 | `/auctions` | Public | Auction heading, count, fixed-price link and listing grid. | Fixed-price link is in the toolbar rather than beside the heading. A single result can leave an awkward grid; card image ratio needs constraints. |
| 9 | `/policies` | Public | Heading and long-form policy copy. | No anchors; long-form width and heading hierarchy need refinement. |
| 10 | `/messages` | Buyer / seller | Heading and list of conversation links. | Rows currently show only listing title and “Open conversation”; no thumbnail, latest message preview, time or unread indicator. |
| 11 | `/register` | Public / auth | Centered single-column registration form card. | Labels are not associated with input IDs; legacy form/error styles. Preserve sign-up and redirect logic. |
| 12 | `/watchlist` | Buyer | Heading and saved-item rows with view/remove actions. | Rows lack visual listing context and consistent status/price presentation. Guest route is middleware-protected. |
| 13 | `/seller` | Seller | Seller dashboard with stat cards, status tabs, listing rows and actions. | Uses one-off status maps and inline Tailwind colours; Create listing contrast issue reported. Tabs are custom buttons; stats are not shared components. |
| 14 | `/account/bids` | Buyer | Buyer bid history in stacked rows with auction/outcome/payment links. | Status text is assembled ad hoc; needs consistent status pills, price formatting and clear next-action hierarchy. |
| 15 | `/how-it-works` | Public | Four step cards and a notice. | Serif card headings and no section anchors; needs shared PageHeader and readable content width. |
| 16 | `/admin/reports` | Admin | Report queue heading, filter, report cards and moderation actions. | Admin-only check exists in page; status/reason labels are formatted ad hoc. Needs shared status map, fields and consistent review actions. |
| 17 | `/seller/offers` | Seller | Offer inbox rows with accept/decline/counter actions. | Raw offer statuses are displayed; forms/buttons are inconsistent and need shared fields and status presentation. |
| 18 | `/notifications` | Buyer / seller (guest prompt) | Client-side session check, unread list, mark-read actions and empty state. | Not in middleware matcher. Guests receive a sign-in prompt rather than a middleware redirect. Rows currently use a generic bell icon; type-specific icon and one clear primary action per row are needed. |
| 19 | `/seller/orders` | Seller | Seller order queue with shipping quote editor and fulfillment editor. | Dense form sections and raw order/quote/shipment statuses; needs role-specific next action and shared field/status components. |
| 20 | `/admin/listings` | Admin | Pending-review listing cards with approve/reject buttons. | Page checks `app_metadata.role`; reject immediately calls existing RPC without a reason field. Add a UI-only reason dialog while preserving the RPC name and exact arguments. |
| 21 | `/account/offers` | Buyer | Buyer offer rows and counteroffer accept/decline actions. | Raw offer statuses and sparse row hierarchy; use shared Price, StatusPill and action components. |
| 22 | `/account/orders` | Buyer / seller | Order list, payment action, fulfillment selection, shipping quote acceptance and receipt confirmation. | Heading/copy needs to describe the buyer view correctly. Dense order cards need status, amount and next action to be more prominent. Preserve all existing payment and RPC logic. |
| 23 | `/listing/[slug]` | Public | Fixed-price detail: image/description/questions left, seller/purchase/shipping information right. | Seller/report actions are separate controls; price and purchase panel hierarchy needs improvement. Existing report actions should be grouped without changing behaviour. |
| 24 | `/category/[slug]` | Public | Category heading and listing grid with suspense skeleton. | Heading and grid use generic legacy styles; needs consistent page header and card treatment. |
| 25 | `/auctions/[slug]` | Public | Auction detail: image/description/questions left, seller/auction live panel/details/shipping right. | Bid form, minimum next bid, seller, delivery details and report actions need clearer grouping. Preserve AuctionLivePanel behaviour and RPC calls. |
| 26 | `/seller/listings/new` | Seller | Multi-section listing form with image upload, listing type, details and pricing. | Uses local hardcoded field/card classes and slate/orange styling; rebuild with shared fields and cards without changing upload/RPC behaviour. |
| 27 | `/account/successor-offers` | Buyer | Second-chance invitation rows and accept/decline actions. | Raw status handling and sparse row layout; needs clear deadline, amount and next action. |
| 28 | `/messages/[conversationId]` | Buyer / seller | Conversation heading, message bubbles and compose form. | No listing context header/thumbnail/price/link. Existing own/other bubble alignment exists but needs consistent brand/neutral styling and timestamps. |
| 29 | `/seller/listings/[id]/edit` | Seller | Listing edit form with save and submit-for-review actions. | One-off field styles, weak status display and form hierarchy. Preserve direct update and `seller_submit_draft` RPC behaviour. |
| 30 | `/seller/listings/[id]` | Seller | Listing preview with status, image gallery, price/auction stats, description and bid activity. | Status and auction values are rendered ad hoc; needs shared status map and Price/Stat components. Ensure highest bid has a distinct row state. |

## Homepage data audit

**Finding: homepage merchandising is sample data, not a live database query.**

- `src/app/page.tsx` imports `mockListings` and `productPhotos` from `src/data/mockListings.ts`, and `categories` from `src/lib/demo-data.ts`.
- The featured Seiko auction is selected from the static `mockListings` array. Its displayed price and bid count are literal values in that sample record; the countdown is hardcoded in the homepage JSX.
- “Ending soon” and “Fresh listings” are derived from the static `mockListings` array.
- Seller ratings and review counts are declared on the `MockListing` records in `src/data/mockListings.ts` (the ten sample seller ratings are 4.9, 4.8, 4.9, 4.7, 5.0, 4.8, 4.9, 4.6, 4.9 and 4.7, with hardcoded review counts 128, 86, 203, 64, 51, 97, 42, 29, 112 and 18); they are not queried from seller reviews/ratings tables by the homepage.
- Seller verification flags are also sample record fields (`sellerVerified`).
- Category counts (for example 248, 186, 132) are hardcoded in the `categories` array in `src/lib/demo-data.ts`.
- “No Reserve” and “Verified Sellers” are hardcoded quick-filter links in `src/app/page.tsx`. The audit does not establish that the destination filters are backed by verified reserve/verification data.
- The source files are retained unchanged in this audit phase. Do not silently present sample values as verified marketplace metrics during the redesign. The home-page visual redesign should preserve the sample-data distinction unless a separate data integration is explicitly approved.

## Status enum audit

The canonical enum definitions were read from `supabase/migrations/20261218044927_initial_schema.sql` (initial schema migration). Values below are exact database enum values and must be the source of truth for the UI status map.

### Listing status — `public.listing_status`

- `DRAFT`
- `PENDING_REVIEW`
- `SCHEDULED`
- `ACTIVE`
- `ENDED`
- `SOLD`
- `UNSOLD`
- `REJECTED`
- `REMOVED`
- `ARCHIVED`

### Auction status — `public.auction_status`

- `SCHEDULED`
- `ACTIVE`
- `AWAITING_PAYMENT`
- `PAYMENT_COMPLETED`
- `FULFILLMENT`
- `COMPLETED`
- `RESOLUTION_REQUIRED`
- `NO_SALE`
- `CANCELLED`

### Order status — `public.order_status`

- `PENDING_PAYMENT`
- `PAID`
- `PREPARING`
- `SHIPPED`
- `DELIVERED`
- `COMPLETED`
- `CANCELLED`
- `PAYMENT_EXPIRED`
- `DISPUTED`

These enums overlap but are not interchangeable. The future `StatusPill` should use a single typed map with a domain discriminator (listing, auction, order), so the same raw value can have context-appropriate meaning. Other status-like columns (offer, shipping quote, shipment, report, payment) are separate domains and should not be forced into these three maps.

## Route protection and navigation checks

### `/notifications`

- The matcher in `src/middleware.ts` includes account, messages, watchlist, seller, admin, login and register routes.
- It does **not** include `/notifications`.
- The notifications page checks the session client-side and displays “Sign in to view your notifications.” plus a sign-in link when there is no session.
- Therefore: the page is not middleware-protected; guests can load the route and see the guest prompt. Its notification query is only run after a user ID is obtained.

### `/admin/listings` header link

- The account dropdown in `src/components/site-header.tsx` includes “Admin reports” for users where `app_metadata.role === "admin"`.
- It does **not** include “Admin listings”.
- The mobile drawer also has the admin reports link only; it has no admin listings link.
- The admin listings page itself checks the role. The middleware matcher protects `/admin/:path*` from guests, but the header navigation is incomplete.

## Foundation audit

- `src/app/globals.css` imports Tailwind and a Google Fonts stylesheet with Inter and Plus Jakarta Sans. Body font is Arial; legacy components use Georgia.
- The stylesheet includes the terracotta palette (`#a64f2d` / `#843c22`), legacy layout blocks and a later BID. palette layer. These coexist and create competing sources of truth.
- Existing styles include repeated/overridden header, browse, listing, auth and form selectors; component-specific class names remain widespread.
- The current root layout renders the shared header and footer, but the header uses a custom dropdown and custom mobile drawer rather than Radix primitives.
- Current package dependencies do not include the requested Radix primitives or `class-variance-authority`. No dependencies were installed during the audit.
- `src/middleware.ts` contains the route matcher and auth redirects. It is explicitly out of scope for modification.

## Acceptance baseline / known limitations

- This phase is an inspection report only; lint, typecheck, build, route HTTP checks, keyboard checks, contrast checks, and responsive screenshots have not yet been run on the new branch.
- The repository's current route inventory is the 30 entries above. The UI PR must preserve all paths and existing route/auth semantics.
- No code under `supabase/`, no payment/Xendit files, no middleware, and no environment files are to be modified by this redesign.
