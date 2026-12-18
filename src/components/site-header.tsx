"use client";

import Link from "next/link";
import { useState } from "react";
import { Search, Menu, X, Gavel, UserRound, Heart, Store, MessageCircle } from "lucide-react";

export function SiteHeader() {
  const [open, setOpen] = useState(false);
  return <header className="site-header">
    <div className="header-main page-shell">
      <Link href="/" className="wordmark" aria-label="Marketplace home"><span className="wordmark-mark"><Gavel size={19} strokeWidth={2}/></span><span>BID<span className="wordmark-period">.</span></span></Link>
      <form action="/search" className="header-search"><Search size={18}/><input name="q" placeholder="Search products, brands and categories" aria-label="Search marketplace"/><button type="submit">Search</button></form>
      <nav className="header-actions" aria-label="Main navigation">
        <Link href="/watchlist"><Heart size={17}/> <span>Watchlist</span></Link>
        <Link href="/messages"><MessageCircle size={17}/> <span>Messages</span></Link>
        <Link href="/login" className="account-link"><UserRound size={17}/> <span>Sign in</span></Link>
        <Link href="/sell" className="sell-header-link"><Store size={16}/> <span>+ Sell</span></Link>
      </nav>
      <button className="mobile-menu" onClick={() => setOpen(!open)} aria-label={open ? "Close menu" : "Open menu"}>{open ? <X/> : <Menu/>}</button>
    </div>
    <div className="category-bar"><nav className="page-shell category-nav"><Link href="/browse">Browse all</Link><Link href="/auctions">Auctions</Link><Link href="/auctions?sort=ending">Ending soon</Link><Link href="/browse?type=fixed">Buy now</Link><Link href="/how-it-works">How bidding works</Link></nav></div>
    {open && <nav className="mobile-drawer"><Link href="/browse" onClick={()=>setOpen(false)}>Browse all</Link><Link href="/auctions" onClick={()=>setOpen(false)}>Auctions</Link><Link href="/watchlist" onClick={()=>setOpen(false)}>Watchlist</Link><Link href="/messages" onClick={()=>setOpen(false)}>Messages</Link><Link href="/sell" onClick={()=>setOpen(false)}>+ Sell an item</Link><Link href="/login" onClick={()=>setOpen(false)}>Sign in</Link></nav>}
  </header>;
}