"use client";

import Link from "next/link";
import { useEffect, useState } from "react";
import { createClient } from "@/lib/supabase/client";

export function SiteFooter() {
  const [signedIn, setSignedIn] = useState(false);
  useEffect(() => {
    let active = true;
    const supabase = createClient();
    supabase.auth.getSession().then(({ data }) => { if (active) setSignedIn(!!data.session?.user); });
    const { data } = supabase.auth.onAuthStateChange((_event, session) => { if (active) setSignedIn(!!session?.user); });
    return () => { active = false; data.subscription.unsubscribe(); };
  }, []);
  return <footer className="site-footer">
    <div className="page-shell footer-inner">
      <div className="footer-brand"><Link href="/" className="wordmark footer-wordmark">BID<span className="wordmark-period">.</span></Link><p>Buy. Bid. Win.</p><span className="footer-region">Philippines · PHP</span></div>
      <div className="footer-column"><strong>Explore</strong><Link href="/browse">Browse listings</Link><Link href="/auctions">Auctions</Link><Link href="/how-it-works">How it works</Link></div>
      <div className="footer-column"><strong>Support</strong><Link href="/help">Help centre</Link><Link href="/policies">Marketplace policies</Link></div>
      {signedIn && <><div className="footer-column"><strong>Seller</strong><Link href="/seller">Seller workspace</Link><Link href="/seller/orders">Seller orders</Link><Link href="/seller/offers">Offers received</Link></div><div className="footer-column"><strong>Account</strong><Link href="/account">Account overview</Link><Link href="/account/orders">My orders</Link><Link href="/notifications">Notifications</Link></div></>}
    </div>
  </footer>;
}
