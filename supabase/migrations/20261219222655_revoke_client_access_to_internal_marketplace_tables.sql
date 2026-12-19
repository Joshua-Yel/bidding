REVOKE ALL PRIVILEGES ON TABLE
  public.auction_events,
  public.idempotency_records,
  public.inventory_reservations,
  public.outbox_events,
  public.platform_settings
FROM anon, authenticated;
