import { createClient } from "npm:@supabase/supabase-js@2";

Deno.serve(async (request) => {
  const expected = Deno.env.get("AUCTION_CRON_SECRET");
  if (!expected || request.headers.get("x-auction-cron-secret") !== expected) {
    return new Response("Unauthorized", { status: 401 });
  }

  const url = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !serviceKey) return Response.json({ error: "Server configuration is incomplete" }, { status: 500 });

  const supabase = createClient(url, serviceKey, { auth: { persistSession: false } });
  const activated = await supabase.rpc("activate_due_auctions");
  const released = await supabase.rpc("release_expired_inventory_reservations");
  const expiredOffers = await supabase.rpc("expire_marketplace_offers");
  if (expiredOffers.error) return Response.json({ error: expiredOffers.error.message }, { status: 500 });
  if (released.error) return Response.json({ error: released.error.message }, { status: 500 });
  if (activated.error) return Response.json({ error: activated.error.message }, { status: 500 });

  const now = new Date().toISOString();
  const due = await supabase.from("auctions").select("id").eq("status", "ACTIVE").lte("ends_at", now).order("ends_at", { ascending: true }).limit(100);
  if (due.error) return Response.json({ error: due.error.message }, { status: 500 });

  const results = [];
  for (const auction of due.data ?? []) {
    const settled = await supabase.rpc("settle_auction", { p_auction_id: auction.id });
    results.push({ auctionId: auction.id, result: settled.data, error: settled.error?.message ?? null });
  }

  const failedSettlements = results.filter((result) => result.error !== null);
  return Response.json(
    {
      activated: activated.data,
      releasedReservations: released.data,
      expiredOffers: expiredOffers.data,
      checked: due.data?.length ?? 0,
      settled: results.length - failedSettlements.length,
      failed: failedSettlements.length,
      results,
    },
    { status: failedSettlements.length > 0 ? 500 : 200 },
  );
});
