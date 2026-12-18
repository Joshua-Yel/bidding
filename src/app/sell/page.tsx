import Link from "next/link";
import { createClient } from "@/lib/supabase/server";

export default async function SellPage() {
  const supabase = await createClient();
  const { data: { user } } = supabase ? await supabase.auth.getUser() : { data: { user: null } };
  return <main className="page-shell">
    <div className="page-heading"><span className="eyebrow">SELL ON THE MARKETPLACE</span><h1>List something for sale.</h1><p>Choose the format that works for your item.</p></div>
    <div className="sell-options">
      <article><span className="eyebrow">AUCTION</span><h2>Let buyers compete.</h2><p>Set a starting price, choose when bidding opens and closes, and optionally add a reserve.</p><Link className="button button-dark" href={user ? "/seller/listings/new?type=AUCTION" : "/login?next=%2Fseller%2Flistings%2Fnew%3Ftype%3DAUCTION"}>{user ? "Create auction listing" : "Sign in to create auction listing"}</Link></article>
      <article><span className="eyebrow">FIXED PRICE</span><h2>Set your price.</h2><p>List an item at a set price. Enable Make an Offer if you&apos;re open to negotiating.</p><Link className="button button-dark" href={user ? "/seller/listings/new?type=FIXED_PRICE" : "/login?next=%2Fseller%2Flistings%2Fnew%3Ftype%3DFIXED_PRICE"}>{user ? "Create fixed-price listing" : "Sign in to create fixed-price listing"}</Link></article>
    </div>
    <p className="notice">Seller listing creation and verification are being connected to the Supabase database. Payment and payout features will be enabled only after a provider is selected.</p>
  </main>;
}