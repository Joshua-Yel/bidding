"use client";

import Link from "next/link";
import { useEffect, useState } from "react";
import { createClient } from "@/lib/supabase/client";

type OrderRow = {
  id: string;
  buyer_id: string;
  seller_id: string;
  status: string;
  item_subtotal_minor: number;
  shipping_minor: number;
  currency: string;
  created_at: string;
  payment_due_at: string | null;
  listings: { title: string; slug: string } | null;
};

export default function MyOrders() {
  const [rows, setRows] = useState<OrderRow[]>([]);
  const [currentUserId, setCurrentUserId] = useState<string | null>(null);
  const [message, setMessage] = useState("Loading your orders…");
  const [busyOrder, setBusyOrder] = useState<string | null>(null);

  useEffect(() => {
    let live = true;
    const paymentReturn = new URLSearchParams(window.location.search).get("payment");
    if (paymentReturn === "return") {
      setMessage("Your return from checkout was received. We’ll update the order after Xendit confirms the payment securely.");
    } else if (paymentReturn === "cancelled") {
      setMessage("Checkout was cancelled. Your order is still awaiting payment if its payment deadline has not passed.");
    }

    try {
      const supabase = createClient();
      supabase.auth.getSession().then(async ({ data: { session } }) => {
        const user = session?.user;
        if (user && live) setCurrentUserId(user.id);
        if (!user) {
          if (live) setMessage("Your session could not be verified. Refresh the page or sign in again.");
          return;
        }
        const { data, error } = await supabase
          .from("orders")
          .select("id,buyer_id,seller_id,status,item_subtotal_minor,shipping_minor,currency,created_at,payment_due_at,listings(title,slug)")
          .or(`buyer_id.eq.${user.id},seller_id.eq.${user.id}`)
          .order("created_at", { ascending: false });
        if (live) {
          setRows((data ?? []) as unknown as OrderRow[]);
          if (error) setMessage(error.message);
          else if (!data?.length && !paymentReturn) setMessage("No orders yet.");
          else if (!paymentReturn) setMessage("");
        }
      });
    } catch {
      setMessage("Connect Supabase to view orders.");
    }
    return () => { live = false; };
  }, []);

  async function pay(orderId: string) {
    setBusyOrder(orderId);
    setMessage("");
    try {
      const supabase = createClient();
      const { data, error } = await supabase.functions.invoke("xendit-payments", {
        body: { orderId },
      });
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

  return (
    <main className="page-shell">
      <div className="page-heading">
        <span className="eyebrow">BUYER AND SELLER WORKSPACE</span>
        <h1>Orders</h1>
        <p>Track purchases, payments and fulfillment.</p>
      </div>
      {rows.length ? (
        <div className="seller-list">
          {rows.map((row) => (
            <div key={row.id}>
              <strong>{row.listings?.title ?? "Marketplace order"}</strong>
              <span>
                ₱{((row.item_subtotal_minor + row.shipping_minor) / 100).toLocaleString("en-PH", { minimumFractionDigits: 2, maximumFractionDigits: 2 })}
                {" · "}{row.status.replaceAll("_", " ")}
              </span>
              {row.buyer_id === currentUserId && row.status === "PENDING_PAYMENT" && (
                <div className="resolution-actions">
                  <span>
                    {row.payment_due_at && new Date(row.payment_due_at).getTime() <= Date.now()
                      ? "Payment deadline passed."
                      : "Complete payment to proceed with this order."}
                  </span>
                  {(!row.payment_due_at || new Date(row.payment_due_at).getTime() > Date.now()) && (
                    <button onClick={() => pay(row.id)} disabled={busyOrder === row.id}>
                      {busyOrder === row.id ? "Preparing checkout…" : "Pay with Xendit"}
                    </button>
                  )}
                </div>
              )}
            </div>
          ))}
        </div>
      ) : (
        <div className="empty-state">{message}<p><Link className="text-link" href="/browse">Browse listings</Link></p></div>
      )}
      {message && rows.length > 0 && <p className="form-message">{message}</p>}
    </main>
  );
}
