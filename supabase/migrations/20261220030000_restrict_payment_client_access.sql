-- Payment records are visible only through a narrow participant-safe projection.
-- Provider payloads, references, and idempotency keys must remain server-side.
revoke all on table public.payments from anon, authenticated;

grant select (
  id,
  order_id,
  provider,
  status,
  amount_minor,
  currency,
  confirmed_at,
  created_at,
  updated_at
) on table public.payments to authenticated;
