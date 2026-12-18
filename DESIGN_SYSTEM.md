# BID. — Design System

A utility-first, high-energy Philippine auction marketplace. The interface should feel like a dependable commerce product: dense enough to browse quickly, clear enough to understand bidding at a glance, and restrained enough that product photography and prices remain the focus.

## Principles
- Product-led layouts; put listings, prices, seller details and time remaining ahead of decorative storytelling.
- Compact, consistent spacing and clear information hierarchy.
- No editorial/luxury serif typography, cream/beige surfaces, terracotta banners, emojis, glassmorphism, gradients, blobs, sparkle effects or oversized empty states.
- Use Lucide line icons only. Standard stroke width is 1.75–2.
- Mobile-first: no page-level horizontal overflow at 375px, 768px or 1280px. Horizontal scrolling is allowed only for explicitly contained rails such as category chips.

## Color tokens
| Token | Value | Job |
|---|---|---|
| `--bg-canvas` | `#F4F5F7` | Main page background |
| `--bg-surface` | `#FFFFFF` | Cards, header, forms, overlays |
| `--bg-subtle` | `#ECEEF2` | Inputs, secondary pills, hover |
| `--border-default` | `#E2E5EB` | Dividers and card borders |
| `--text-primary` | `#111318` | Headings, prices, key labels |
| `--text-secondary` | `#4B5563` | Metadata and navigation |
| `--text-muted` | `#6B7280` | Hints, timestamps, placeholders |
| `--brand-primary` | `#D9381E` | Logo accent, + Sell, live dot, urgent timer, outbid |
| `--brand-primary-hover` | `#B92C16` | Hover for brand actions |
| `--action-dark` | `#181A20` | Place Bid, Search and primary purchase actions |
| `--status-success` | `#0F766E` | Reserve met, leading bid, verified seller |
| `--status-warning` | `#D97706` | Ending within one hour, but not critical |

## Typography
- UI font stack: Inter / Inter Tight with system sans-serif fallbacks.
- Page titles: 22–26px, bold, tight tracking.
- Listing price: 16–18px, extra-bold.
- Listing title: 13–14px, medium, maximum two lines.
- Metadata: 11–12px, medium.
- Badges and timers: 9–11px, semibold.
- Apply tabular numerals to all prices, bid counts, minimum increments and countdowns.

## Component rules
- Header: compact white utility bar, prominent search, quiet navigation, signal-red `+ Sell` action.
- Primary transactional actions: dark charcoal buttons. Reserve red for brand actions and urgency.
- Listing cards: consistent image ratio, compact category/title/seller metadata, clear price and bid count, separated countdown row.
- Auction states: red live dot for active auctions; amber for under one hour; red countdown only under fifteen minutes.
- Success states: teal only for verified/leading/reserve-met states.
- Empty states: concise copy and compact containers; avoid large wireframe placeholders.
- Inputs: white surfaces, crisp neutral border, compact radius and visible focus state.
- Icons: Lucide line icons, no emoji glyphs.

## Responsive behavior
- Desktop: four listing columns on wide layouts; three at tablet/medium widths.
- Mobile: two listing columns, compact cards and a single-column detail layout.
- Category chips may scroll horizontally inside their own rail; the document itself must never scroll horizontally.
