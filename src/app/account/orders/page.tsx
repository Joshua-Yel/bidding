"use client";

import Link from "next/link";
import { useEffect, useState } from "react";
import { createClient } from "@/lib/supabase/client";
import { StatusPill, Price } from "@/components/ui";

type AddressSnapshot = {
  recipient_name?: string;
  phone?: string;
  address_line_1?: string;
  address_line_2?: string;
  barangay?: string;
  city?: string;
  province?: string;
  postal_code?: string;
};

type ShipmentRow = {
  id: string;
  carrier: string | null;
  tracking_number: string | null;
  tracking_url: string | null;
  status: string;
  shipped_at: string | null;
  delivered_at: string | null;
  seller_note: string | null;
};

type OrderRow = {
  id: string;
  buyer_id: string;
  seller_id: string;
  status: string;
  item_subtotal_minor: number;
  shipping_minor: number;
  shipping_quote_minor: number | null;
  shipping_quote_status: string;
  shipping_quote_note: string | null;
  shipping_quote_due_at: string | null;
  currency: string;
  created_at: string;
  payment_due_at: string | null;
  fulfillment_method: string | null;
  shipping_address_snapshot: AddressSnapshot | null;
  shipments: ShipmentRow | ShipmentRow[] | null;
  listings: { title: string; slug: string } | null;
};

function shipmentFor(row: OrderRow) {
  return Array.isArray(row.shipments) ? row.shipments[0] ?? null : row.shipments;
}

function FulfillmentForm({ row }: { row: OrderRow }) {
  const orderId = row.id;
  const [method, setMethod] = useState(row.fulfillment_method ?? "SHIP");
  const [address, setAddress] = useState({
    recipient_name: row.shipping_address_snapshot?.recipient_name ?? "",
    phone: row.shipping_address_snapshot?.phone ?? "",
    address_line_1: row.shipping_address_snapshot?.address_line_1 ?? "",
    address_line_2: row.shipping_address_snapshot?.address_line_2 ?? "",
    barangay: row.shipping_address_snapshot?.barangay ?? "",
    city: row.shipping_address_snapshot?.city ?? "",
    province: row.shipping_address_snapshot?.province ?? "",
    postal_code: row.shipping_address_snapshot?.postal_code ?? "",
  });
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState("");

  function update(field: keyof typeof address, value: string) {
    setAddress((current) => ({ ...current, [field]: value }));
  }

  async function save() {
    setBusy(true);
    setMessage("");
    try {
      const supabase = createClient();
      const { error } = await supabase.rpc("buyer_set_order_fulfillment", {
        p_order_id: orderId,
        p_method: method,
        p_address: method === "SHIP" ? address : null,
      });
      if (error) throw error;
      window.location.reload();
    } catch (error) {
      setMessage(error instanceof Error ? error.message : "Could not save delivery details.");
      setBusy(false);
    }
  }

  return (
    <section className="resolution-actions" aria-label="Choose order fulfillment">
      <strong>Choose how you will receive this order</strong>
      <label htmlFor={`fulfillment-${orderId}`}>Fulfillment</label>
      <select id={`fulfillment-${orderId}`} value={method} onChange={(event) => setMethod(event.target.value)} disabled={busy}>
        <option value="SHIP">Ship to my address</option>
        <option value="PICKUP">Arrange pickup</option>
      </select>
      {method === "SHIP" && (
        <div className="form-grid">
          <label>Recipient name<input value={address.recipient_name} onChange={(event) => update("recipient_name", event.target.value)} /></label>
          <label>Phone number<input value={address.phone} onChange={(event) => update("phone", event.target.value)} /></label>
          <label>Address line 1<input value={address.address_line_1} onChange={(event) => update("address_line_1", event.target.value)} placeholder="House/building and street" /></label>
          <label>Address line 2<input value={address.address_line_2} onChange={(event) => update("address_line_2", event.target.value)} /></label>
          <label>Barangay<input value={address.barangay} onChange={(event) => update("barangay", event.target.value)} /></label>
          <label>City / Municipality<input value={address.city} onChange={(event) => update("city", event.target.value)} /></label>
          <label>Province<input value={address.province} onChange={(event) => update("province", event.target.value)} /></label>
          <label>Postal code<input value={address.postal_code} onChange={(event) => update("postal_code", event.target.value)} /></label>
        </div>
      )}
      <button onClick={save} disabled={busy}>{busy ? "Saving…" : "Save fulfillment details"}</button>
      {message && <p className="form-message" role="alert">{message}</p>}
    </section>
  );
}

export default function MyOrders() {
  const [rows, setRows] = useState<OrderRow[]>([]);
  const [currentUserId, setCurrentUserId] = useState<string | null>(null);
  const [message, setMessage] = useState("Loading your orders…");
  const [busyOrder, setBusyOrder] = useState<string | null>(null);

  async function loadOrders() {
    const supabase = createClient();
    const { data: { session } } = await supabase.auth.getSession();
    const user = session?.user;
    if (!user) {
      setMessage("Your session could not be verified. Refresh the page or sign in again.");
      return;
    }
    setCurrentUserId(user.id);
    const { data, error } = await supabase
      .from("orders")
      .select("id,buyer_id,seller_id,status,item_subtotal_minor,shipping_minor,shipping_quote_minor,shipping_quote_status,shipping_quote_note,shipping_quote_due_at,currency,created_at,payment_due_at,fulfillment_method,shipping_address_snapshot,shipments(id,carrier,tracking_number,tracking_url,status,shipped_at,delivered_at,seller_note),listings(title,slug)")
      .or(`buyer_id.eq.${user.id},seller_id.eq.${user.id}`)
      .order("created_at", { ascending: false });
    if (error) throw error;
    setRows((data ?? []) as unknown as OrderRow[]);
    setMessage(data?.length ? "" : "No orders yet.");
  }

  useEffect(() => {
    let live = true;
    const paymentReturn = new URLSearchParams(window.location.search).get("payment");
    if (paymentReturn === "return") {
      setMessage("Your return from checkout was received. We’ll update the order after Xendit confirms the payment securely.");
    } else if (paymentReturn === "cancelled") {
      setMessage("Checkout was cancelled. Your order is still awaiting payment if its payment deadline has not passed.");
    }
    const supabase = createClient();
    supabase.auth.getSession().then(async ({ data: { session } }) => {
      const user = session?.user;
      if (!user) {
        if (live) setMessage("Your session could not be verified. Refresh the page or sign in again.");
        return;
      }
      const { data, error } = await supabase
        .from("orders")
        .select("id,buyer_id,seller_id,status,item_subtotal_minor,shipping_minor,shipping_quote_minor,shipping_quote_status,shipping_quote_note,shipping_quote_due_at,currency,created_at,payment_due_at,fulfillment_method,shipping_address_snapshot,shipments(id,carrier,tracking_number,tracking_url,status,shipped_at,delivered_at,seller_note),listings(title,slug)")
        .or(`buyer_id.eq.${user.id},seller_id.eq.${user.id}`)
        .order("created_at", { ascending: false });
      if (!live) return;
      setCurrentUserId(user.id);
      setRows((data ?? []) as unknown as OrderRow[]);
      if (error) setMessage(error.message);
      else if (!data?.length && !paymentReturn) setMessage("No orders yet.");
      else if (!paymentReturn) setMessage("");
    }).catch((error: unknown) => {
      if (live) setMessage(error instanceof Error ? error.message : "Could not load orders.");
    });
    return () => { live = false; };
  }, []);

  async function pay(orderId: string) {
    setBusyOrder(orderId);
    setMessage("");
    try {
      const supabase = createClient();
      const { data, error } = await supabase.functions.invoke("xendit-payments", { body: { orderId } });
      if (error) throw error;
      if (typeof data?.paymentUrl !== "string" || !data.paymentUrl.startsWith("https://")) {
        throw new Error(data?.error ?? "The payment provider did not return a valid checkout link.");
      }
      window.location.assign(data.paymentUrl);
    } catch (error) {
      setMessage(error instanceof Error ? error.message : "Could not start checkout. Please try again.");
      setBusyOrder(null);
    }
  }

  async function acceptShippingQuote(orderId: string) {
    setBusyOrder(orderId);
    setMessage("");
    try {
      const supabase = createClient();
      const { error } = await supabase.rpc("buyer_accept_shipping_quote", { p_order_id: orderId });
      if (error) throw error;
      await loadOrders();
    } catch (error) {
      setMessage(error instanceof Error ? error.message : "Could not accept the shipping quote.");
    } finally {
      setBusyOrder(null);
    }
  }

  async function confirmReceived(orderId: string) {
    setBusyOrder(orderId);
    try {
      const supabase = createClient();
      const { error } = await supabase.rpc("buyer_confirm_order_received", { p_order_id: orderId });
      if (error) throw error;
      await loadOrders();
    } catch (error) {
      setMessage(error instanceof Error ? error.message : "Could not confirm receipt.");
    } finally {
      setBusyOrder(null);
    }
  }

  return (
    <main className="page-shell">
      <div className="page-heading">
        <span className="eyebrow">BUYER AND SELLER WORKSPACE</span>
        <h1>Orders</h1>
        <p>Track purchases, payments and fulfillment.</p>
      </div>
      {rows.length ? (
        <div className="seller-list">
          {rows.map((row) => {
            const shipment = shipmentFor(row);
            const address = row.shipping_address_snapshot;
            return (
              <div key={row.id}>
                <strong>{row.listings?.title ?? "Marketplace order"}</strong>
                <span>
                  ₱{((row.item_subtotal_minor + row.shipping_minor) / 100).toLocaleString("en-PH", { minimumFractionDigits: 2, maximumFractionDigits: 2 })}
                  {" · "}{row.status.replaceAll("_", " ")}
                </span>
                {row.buyer_id === currentUserId && row.status === "PENDING_PAYMENT" && row.fulfillment_method === "SHIP" && (
                  <div className="resolution-actions">
                    <strong>Shipping quote</strong>
                    {row.shipping_quote_status === "REQUESTED" && <><span>Step 2 of 3 · Waiting for the seller’s delivery quote. Payment is paused until you accept the quote.</span>{row.shipping_quote_due_at && <span>Seller quote deadline: {new Date(row.shipping_quote_due_at).toLocaleString("en-PH")}</span>}</> }
                    {row.shipping_quote_status === "QUOTED" && row.shipping_quote_minor !== null && (
                      <>
                        <span>Step 2 of 3 · Seller’s shipping quote: ₱{(row.shipping_quote_minor / 100).toLocaleString("en-PH", { minimumFractionDigits: 2, maximumFractionDigits: 2 })}</span>
                        {row.shipping_quote_note && <span>Seller note: {row.shipping_quote_note}</span>}
                        <button onClick={() => acceptShippingQuote(row.id)} disabled={busyOrder === row.id}>{busyOrder === row.id ? "Accepting…" : "Accept shipping quote"}</button>
                      </>
                    )}
                    {row.shipping_quote_status === "ACCEPTED" && <span>Step 3 of 3 · Shipping quote accepted. You can now complete payment.</span>}
                  </div>
                )}
                {row.buyer_id === currentUserId && row.status === "PENDING_PAYMENT" && row.fulfillment_method === "PICKUP" && (
                  <div className="resolution-actions"><strong>Step 1 of 2 · Pickup selected</strong><span>No shipping fee or seller quote is required. Continue to payment below.</span></div>
                )}
                {row.buyer_id === currentUserId && row.status === "PENDING_PAYMENT" && row.fulfillment_method && (row.fulfillment_method === "PICKUP" || row.shipping_quote_status === "ACCEPTED") && (
                  <div className="resolution-actions">
                    <span>{row.fulfillment_method === "PICKUP" ? "Step 2 of 2" : "Step 3 of 3"} · Complete payment. Total: ₱{((row.item_subtotal_minor + row.shipping_minor) / 100).toLocaleString("en-PH", { minimumFractionDigits: 2, maximumFractionDigits: 2 })}</span>
                    {(!row.payment_due_at || new Date(row.payment_due_at).getTime() > Date.now()) && (
                      <button onClick={() => pay(row.id)} disabled={busyOrder === row.id}>{busyOrder === row.id ? "Preparing checkout…" : "Pay with Xendit"}</button>
                    )}
                  </div>
                )}
                {row.buyer_id === currentUserId && row.status === "PENDING_PAYMENT" && !row.fulfillment_method && (
                  <div className="mb-4"><strong className="text-sm font-bold text-slate-900">Step 1 · Choose shipping or pickup</strong><p className="mt-1 text-sm text-slate-500">For shipping, enter your address so the seller can quote delivery. Pickup skips the quote.</p><FulfillmentForm row={row} /></div>
                )}
                {row.fulfillment_method && (
                  <div className="resolution-actions">
                    <strong>{row.fulfillment_method === "PICKUP" ? "Pickup" : "Shipping"} · <StatusPill domain="order" status={row.status}/></strong>
                    {address && <span>{address.recipient_name} · {address.phone} · {[address.address_line_1, address.address_line_2, address.barangay, address.city, address.province, address.postal_code].filter(Boolean).join(", ")}</span>}
                    {shipment?.carrier && shipment.carrier !== "PICKUP" && <span>Courier: {shipment.carrier}</span>}
                    {shipment?.tracking_number && <span>Tracking number: {shipment.tracking_number}</span>}
                    {shipment?.tracking_url && <a className="text-link" href={shipment.tracking_url} target="_blank" rel="noreferrer">Open tracking page</a>}
                    {shipment?.seller_note && <span>Seller note: {shipment.seller_note}</span>}
                    {row.fulfillment_method === "PICKUP" && row.status === "SHIPPED" && <strong>Ready for pickup — coordinate the handoff with the seller.</strong>}
                    {row.status === "SHIPPED" && <button onClick={() => confirmReceived(row.id)} disabled={busyOrder === row.id}>{busyOrder === row.id ? "Confirming…" : "Confirm I received this order"}</button>}
                    {shipment?.delivered_at && <span>Received: {new Date(shipment.delivered_at).toLocaleString("en-PH")}</span>}
                  </div>
                )}
              </div>
            );
          })}
        </div>
      ) : (
        <div className="empty-state">{message}<p><Link className="text-link" href="/browse">Browse listings</Link></p></div>
      )}
      {message && rows.length > 0 && <p className="form-message">{message}</p>}
    </main>
  );
}
