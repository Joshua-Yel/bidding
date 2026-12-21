# BID. design system

## Product principles

BID. is an auction-first Philippine marketplace. The interface should communicate trust, clear transaction state, and speed. Prefer compact, information-dense layouts over generic storefront decoration. Avoid gradients, heavy shadows, pill-shaped everything, and unnecessary animation.

## Colour tokens

Tokens are defined in `src/app/globals.css` under Tailwind's `@theme` directive.

| Token | Value | Use |
|---|---|---|
| `canvas` | `#F4F5F7` | App/page background |
| `surface` | `#FFFFFF` | Cards, menus, dialogs, fields |
| `subtle` | `#ECEEF2` | Quiet surfaces, hover backgrounds |
| `border` | `#E2E5EB` | 1px separators and control borders |
| `ink` | `#111318` | Primary text |
| `ink-2` | `#4B5563` | Secondary text |
| `ink-3` | `#6B7280` | Muted text (verify contrast before using for body copy) |
| `brand` | `#D9381E` | Brand accent and focus ring |
| `brand-hover` | `#B92C16` | Brand hover state |
| `action` | `#181A20` | Dark primary actions |
| `success` | `#0F766E` | Success state |
| `success-soft` | `#E8F5F2` | Success surface |
| `warning` | `#D97706` | Warning state |
| `warning-soft` | `#FFF5E6` | Warning surface |
| `danger` | `#B42318` | Destructive/error state |
| `danger-soft` | `#FEECEB` | Destructive/error surface |
| `info` | `#175CD3` | Informational state |
| `info-soft` | `#EFF8FF` | Informational surface |

Status foregrounds must be paired with their soft surface tokens and checked for WCAG contrast. Never rely on colour alone: include readable status text. Brand red is 4.25:1 against the canvas, so small brand-coloured text uses the darker brand-hover token (5.60:1); the brand token remains suitable for white text on its filled action surface.

## Typography

- One family: Inter, loaded through `next/font/google` in the root layout.
- Headings: 700–800 weight, tight negative tracking, no serif face.
- Body: 14–16px, 1.45–1.7 line height depending on density.
- Metadata: 12–13px; use `ink-2` or a contrast-verified darker muted colour.
- Prices, bids, countdowns and counts use tabular numerals (`font-variant-numeric: tabular-nums`).

## Spacing and geometry

- Base spacing unit: 4px.
- Standard page container: max-width 1280px.
- Horizontal page gutters: 24px desktop, 16px mobile.
- Cards and inputs: 8px radius, 1px border.
- Buttons: 6px radius.
- Shadows: sticky header and floating dropdowns only; use borders for other surfaces.
- Responsive checkpoints: 375px, 768px and 1280px.

## Motion and accessibility

- Hover/focus transitions: 150–200ms, no large movement.
- Respect `prefers-reduced-motion`.
- Every interactive element has a visible 2px brand-colour focus ring.
- Dialogs and menus must be keyboard-operable and return focus to their trigger.
- Labels are visible and programmatically associated with their form controls.
- Body text contrast target is at least 4.5:1; large text target is at least 3:1.

## Component usage

- Use `Button` for actions; choose primary, dark, secondary, ghost or danger variants.
- Use `Field` to pair a visible label, control, help text and error text.
- Use `StatusPill` for persisted lifecycle states. Provide the domain (listing, auction, order, offer, payment, shipment, report or shipping quote) so overlapping enum values do not become ambiguous.
- Use `Price` for PHP values and `Countdown` for live countdowns.
- Use `Card`, `Section`, `PageHeader`, `EmptyState`, `Skeleton` and `Stat` to keep page structure consistent.
- Use Radix primitives for accessible behaviour only. All visual styling remains in BID. CSS; do not copy shadcn component implementations.
