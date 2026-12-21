import { Suspense } from "react";
import Link from "next/link";
import { getCurrentUser } from "@/lib/supabase/server";
import { PageHeader } from "@/components/ui";

async function SellOptions() {
  const user = await getCurrentUser();
  return <div className="sell-options">
    <article><span className="eyebrow">AUCTION</span><h2>Let buyers compete.</h2><p>Set a starting price, choose when bidding opens and closes, and optionally add a reserve.</p><Link className="button button-dark" href={user ? "/seller/listings/new?type=AUCTION" : "/login?next=%2Fseller%2Flistings%2Fnew%3Ftype%3DAUCTION"}>Create auction listing</Link></article>
    <article><span className="eyebrow">FIXED PRICE</span><h2>Set your price.</h2><p>List an item at a set price. Enable Make an Offer if you&apos;re open to negotiating.</p><Link className="button button-dark" href={user ? "/seller/listings/new?type=FIXED_PRICE" : "/login?next=%2Fseller%2Flistings%2Fnew%3Ftype%3DFIXED_PRICE"}>Create fixed-price listing</Link></article>
  </div>;
}

export default function SellPage() {
  return <main className="page-shell">
    <PageHeader eyebrow="Sell on the marketplace" title="List something for sale." description="Choose the format that works for your item."/>
    <Suspense fallback={<div className="sell-options" aria-busy="true"><article className="empty-state">Checking your seller session…</article><article className="empty-state">Loading listing options…</article></div>}><SellOptions/></Suspense>
    <p className="notice">Listings are reviewed before publication. Buyers complete payment through secure checkout after an order is created. Seller payout timing is not currently shown in this workspace.</p>
  </main>;
}
