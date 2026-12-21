"use client";

import { useEffect, useState } from "react";
import { createClient } from "@/lib/supabase/client";
import { Price, StatusPill, PageHeader } from "@/components/ui";

type ShipmentRow = {
  id: string;
  carrier: string | null;
  tracking_number: string | null;
  tracking_url: string | null;
  status: string;
  seller_note: string | null;
};

type OrderRow = {
  id: string;
  status: string;
  payment_due_at: string | null;
  auction_id: string | null;
  item_subtotal_minor: number;
  shipping_minor: number;
  shipping_quote_minor: number | null;
  shipping_quote_status: string;
  shipping_quote_note: string | null;
  shipping_quote_due_at: string | null;
  fulfillment_method: string | null;
  shipping_address_snapshot: {
    recipient_name?: string;
    phone?: string;
    address_line_1?: string;
    address_line_2?: string;
    barangay?: string;
    city?: string;
    province?: string;
    postal_code?: string;
  } | null;
  shipments: ShipmentRow | ShipmentRow[] | null;
  listings: { title: string } | null;
  auctions: { status: string } | null;
};

function shipmentFor(row: OrderRow) {
  return Array.isArray(row.shipments) ? row.shipments[0] ?? null : row.shipments;
}

function ShippingQuoteEditor({ row, onRefresh }: { row: OrderRow; onRefresh: () => Promise<void> }) {
  const [amount, setAmount] = useState(row.shipping_quote_minor === null ? "" : (row.shipping_quote_minor / 100).toFixed(2));
  const [note, setNote] = useState(row.shipping_quote_note ?? "");
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState("");

  async function submit() {
    const value = Number(amount);
    if (!Number.isFinite(value) || value < 0 || Math.round(value * 100) !== value * 100) {
      setMessage("Enter a valid amount in pesos (up to two decimal places).");
      return;
    }
    setBusy(true);
    setMessage("");
    try {
      const supabase = createClient();
      const { error } = await supabase.rpc("seller_submit_shipping_quote", {
        p_order_id: row.id,
        p_shipping_minor: Math.round(value * 100),
        p_note: note,
      });
      if (error) throw error;
      await onRefresh();
    } catch (error) {
      setMessage(error instanceof Error ? error.message : "Could not submit the shipping quote.");
    } finally {
      setBusy(false);
    }
  }

  return (
    <section className="resolution-actions">
      <strong>{row.shipping_quote_status === "QUOTED" ? "Update shipping quote" : "Submit shipping quote"}</strong>
      <label>Shipping fee (₱)<input type="number" min="0" step="0.01" value={amount} onChange={(event) => setAmount(event.target.value)} /></label>
      <label>Note for buyer (optional)<textarea rows={2} value={note} onChange={(event) => setNote(event.target.value)} placeholder="Courier estimate, delivery coverage, or other details" /></label>
      <button onClick={submit} disabled={busy}>{busy ? "Submitting…" : "Send shipping quote"}</button>
      {message && <p className="form-message" role="alert">{message}</p>}
    </section>
  );
}

function FulfillmentEditor({ row, onRefresh }: { row: OrderRow; onRefresh: () => Promise<void> }) {
  const existing = shipmentFor(row);
  const [carrier, setCarrier] = useState(existing?.carrier ?? "");
  const [tracking, setTracking] = useState(existing?.tracking_number ?? "");
  const [trackingUrl, setTrackingUrl] = useState(existing?.tracking_url ?? "");
  const [note, setNote] = useState(existing?.seller_note ?? "");
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState("");

  async function save() {
    setBusy(true);
    setMessage("");
    try {
      const supabase = createClient();
      const { error } = await supabase.rpc("seller_start_order_fulfillment", {
        p_order_id: row.id,
        p_carrier: carrier,
        p_tracking_number: tracking,
        p_tracking_url: trackingUrl,
        p_seller_note: note,
      });
      if (error) throw error;
      await onRefresh();
    } catch (error) {
      setMessage(error instanceof Error ? error.message : "Could not save fulfillment details.");
    } finally {
      setBusy(false);
    }
  }

  async function markShipped() {
    setBusy(true);
    setMessage("");
    try {
      const supabase = createClient();
      const { error } = await supabase.rpc("seller_mark_order_shipped", { p_order_id: row.id });
      if (error) throw error;
      await onRefresh();
    } catch (error) {
      setMessage(error instanceof Error ? error.message : "Could not update shipment status.");
    } finally {
      setBusy(false);
    }
  }

  return (
    <section className="resolution-actions">
      <strong>{row.fulfillment_method === "PICKUP" ? "Prepare pickup" : "Prepare shipment"}</strong>
      {row.fulfillment_method === "SHIP" && (
        <div className="form-grid">
          <label>Courier / delivery provider<input value={carrier} onChange={(event) => setCarrier(event.target.value)} placeholder="e.g. J&T, LBC, Lalamove" /></label>
          <label>Tracking number (if available)<input value={tracking} onChange={(event) => setTracking(event.target.value)} /></label>
          <label>Tracking URL (optional)<input type="url" value={trackingUrl} onChange={(event) => setTrackingUrl(event.target.value)} placeholder="https://" /></label>
        </div>
      )}
      <label>Note for buyer<textarea value={note} onChange={(event) => setNote(event.target.value)} rows={2} placeholder={row.fulfillment_method === "PICKUP" ? "Pickup location, schedule, and instructions" : "Packing or delivery instructions"} /></label>
      <button onClick={save} disabled={busy}>{busy ? "Saving…" : "Save fulfillment details"}</button>
      {existing && <button onClick={markShipped} disabled={busy}>{row.fulfillment_method === "PICKUP" ? "Mark ready for pickup" : "Mark as shipped"}</button>}
      {message && <p className="form-message" role="alert">{message}</p>}
    </section>
  );
}

export default function SellerOrders() {
  const [rows, setRows] = useState<OrderRow[]>([]);
  const [message, setMessage] = useState("Loading seller orders…");
  const [busy, setBusy] = useState<string | null>(null);

  async function loadOrders() {
    const supabase = createClient();
    const { data: { session } } = await supabase.auth.getSession();
    const user = session?.user;
    if (!user) throw new Error("Your session could not be verified. Refresh the page or sign in again.");
    const { data, error } = await supabase
      .from("orders")
      .select("id,status,payment_due_at,auction_id,item_subtotal_minor,shipping_minor,shipping_quote_minor,shipping_quote_status,shipping_quote_note,shipping_quote_due_at,fulfillment_method,shipping_address_snapshot,shipments(id,carrier,tracking_number,tracking_url,status,seller_note),listings(title),auctions(status)")
      .eq("seller_id", user.id)
      .order("created_at", { ascending: false });
    if (error) throw error;
    setRows((data ?? []) as unknown as OrderRow[]);
    setMessage(data?.length ? "" : "No seller orders yet.");
  }

  useEffect(() => {
    let active = true;
    const supabase = createClient();
    supabase.auth.getSession().then(async ({ data: { session } }) => {
      const user = session?.user;
      if (!user) {
        if (active) setMessage("Your session could not be verified. Refresh the page or sign in again.");
        return;
      }
      const { data, error } = await supabase
        .from("orders")
        .select("id,status,payment_due_at,auction_id,item_subtotal_minor,shipping_minor,shipping_quote_minor,shipping_quote_status,shipping_quote_note,shipping_quote_due_at,fulfillment_method,shipping_address_snapshot,shipments(id,carrier,tracking_number,tracking_url,status,seller_note),listings(title),auctions(status)")
        .eq("seller_id", user.id)
        .order("created_at", { ascending: false });
      if (!active) return;
      if (error) setMessage(error.message);
      else {
        setRows((data ?? []) as unknown as OrderRow[]);
        setMessage(data?.length ? "" : "No seller orders yet.");
      }
    }).catch((error: unknown) => {
      if (active) setMessage(error instanceof Error ? error.message : "Could not load seller orders.");
    });
    return () => { active = false; };
  }, []);

  async function refresh() {
    await loadOrders();
  }

  async function resolve(auctionId: string, choice: string) {
    setBusy(auctionId);
    try {
      const supabase = createClient();
      const { error } = await supabase.rpc("select_nonpayment_resolution", { p_auction_id: auctionId, p_resolution: choice });
      if (error) throw error;
      setMessage("Resolution recorded. The auction status has been updated.");
      await refresh();
    } catch (error) {
      setMessage(error instanceof Error ? error.message : "Could not record resolution.");
    } finally {
      setBusy(null);
    }
  }

  const due = (date: string | null) => !!date && new Date(date).getTime() <= Date.now();

  return (
    <main className="page-shell">
      <div className="page-heading">
        <span className="eyebrow">SELLER WORKSPACE</span>
        <h1>Orders</h1>
        <p>Manage paid orders, shipping, pickup and unpaid auction outcomes.</p>
      </div>
      {rows.length ? (
        <div className="seller-list">
          {rows.map((row) => {
            const shipment = shipmentFor(row);
            const address = row.shipping_address_snapshot;
            return (
              <div key={row.id}>
                <strong>{row.listings?.title ?? "Marketplace order"}</strong>
                <span>{row.status.replaceAll("_", " ")} · ₱{(row.item_subtotal_minor / 100).toLocaleString("en-PH")}</span>
                {address && (
                  <span>Ship to: {address.recipient_name} · {address.phone} · {[address.address_line_1, address.address_line_2, address.barangay, address.city, address.province, address.postal_code].filter(Boolean).join(", ")}</span>
                )}
                {row.status === "PENDING_PAYMENT" && !row.fulfillment_method && <span>Buyer is choosing shipping or pickup. No action is needed yet.</span>}{row.status === "PAID" && !row.fulfillment_method && <span>Waiting for the buyer to choose shipping or pickup before you prepare the order.</span>}
                {row.status === "PENDING_PAYMENT" && row.fulfillment_method === "SHIP" && (
                  <>
                    <span>Buyer requested shipping. Step 2: send a delivery quote before the buyer can pay. Item subtotal: ₱{(row.item_subtotal_minor / 100).toLocaleString("en-PH", { minimumFractionDigits: 2, maximumFractionDigits: 2 })}.</span>{row.shipping_quote_due_at && <span>Quote deadline: {new Date(row.shipping_quote_due_at).toLocaleString("en-PH")}</span>}
                    {row.shipping_quote_status === "ACCEPTED" ? (
                      <span>Buyer accepted the ₱{(row.shipping_minor / 100).toLocaleString("en-PH", { minimumFractionDigits: 2, maximumFractionDigits: 2 })} shipping fee. The order is now waiting for payment.</span>
                    ) : <ShippingQuoteEditor row={row} onRefresh={refresh} />}
                  </>
                )}
                {row.status === "PENDING_PAYMENT" && row.fulfillment_method === "PICKUP" && <span>Buyer selected pickup. No shipping quote is needed; awaiting buyer payment.</span>}
                {row.fulfillment_method && row.status !== "COMPLETED" && (
                  <span>{row.fulfillment_method === "PICKUP" ? "Pickup requested" : "Shipping requested"}</span>
                )}
                {row.fulfillment_method && (row.status === "PAID" || row.status === "PREPARING") && (
                  <FulfillmentEditor row={row} onRefresh={refresh} />
                )}
                {row.status === "SHIPPED" && <span>{row.fulfillment_method === "PICKUP" ? "Marked ready for pickup; waiting for buyer confirmation." : "Dispatched; waiting for buyer delivery confirmation."}</span>}
                {row.status === "DELIVERED" && (
                  <div className="resolution-actions">
                    <span>Buyer confirmed receipt.</span>
                    <button disabled={busy === row.id} onClick={async () => {
                      setBusy(row.id);
                      try {
                        const supabase = createClient();
                        const { error } = await supabase.rpc("seller_complete_order", { p_order_id: row.id });
                        if (error) throw error;
                        await refresh();
                      } catch (error) {
                        setMessage(error instanceof Error ? error.message : "Could not complete the order.");
                      } finally {
                        setBusy(null);
                      }
                    }}>{busy === row.id ? "Updating…" : "Complete order"}</button>
                  </div>
                )}
                {shipment?.tracking_number && <span>Tracking: {shipment.tracking_number}</span>}
                {shipment?.seller_note && <span>Note: {shipment.seller_note}</span>}
                {row.auction_id && ((row.status === "PENDING_PAYMENT" && due(row.payment_due_at)) || (row.status === "PAYMENT_EXPIRED" && row.auctions?.status === "RESOLUTION_REQUIRED")) && (
                  <div className="resolution-actions">
                    <span>Payment deadline passed. Choose an outcome:</span>
                    <button onClick={() => resolve(row.auction_id!, "OFFER_TO_NEXT_BIDDER")} disabled={busy === row.auction_id}>Offer to next bidder</button>
                    <button onClick={() => resolve(row.auction_id!, "RELIST")} disabled={busy === row.auction_id}>Relist</button>
                    <button onClick={() => resolve(row.auction_id!, "END_WITHOUT_SALE")} disabled={busy === row.auction_id}>End without sale</button>
                  </div>
                )}
              </div>
            );
          })}
        </div>
      ) : <div className="empty-state">{message}</div>}
      {message && rows.length > 0 && <p className="form-message">{message}</p>}
    </main>
  );
}
