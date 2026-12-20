"use client";

import Link from "next/link";
import { useEffect, useState } from "react";
import { useRouter } from "next/navigation";
import { Search, Menu, X, Gavel, UserRound, Heart, Store, MessageCircle, ChevronDown, LogOut, Package, Bell, ShieldCheck } from "lucide-react";
import { createClient } from "@/lib/supabase/client";

type HeaderUser = { id: string; email?: string; name?: string; isAdmin?: boolean };

export function SiteHeader() {
  const [open, setOpen] = useState(false);
  const [accountOpen, setAccountOpen] = useState(false);
  const [user, setUser] = useState<HeaderUser | null>(null);
  const [unread, setUnread] = useState(0);
  const router = useRouter();

  useEffect(() => {
    let alive = true;
    let authSubscription: { unsubscribe: () => void } | undefined;
    let channel: ReturnType<ReturnType<typeof createClient>["channel"]> | undefined;

    try {
      const supabase = createClient();
      async function loadUnread(userId: string) {
        const { count, error } = await supabase.from("notifications").select("id", { count: "exact", head: true }).eq("user_id", userId).is("read_at", null);
        if (alive && !error) setUnread(count ?? 0);
      }
      supabase.auth.getSession().then(({ data }) => {
        const currentUser = data.session?.user;
        if (!alive) return;
        setUser(currentUser ? { id: currentUser.id, email: currentUser.email, name: currentUser.user_metadata?.full_name ?? currentUser.user_metadata?.name, isAdmin: currentUser.app_metadata?.role === "admin" } : null);
        if (currentUser) {
          void loadUnread(currentUser.id);
          channel = supabase.channel(`notifications-header-${currentUser.id}`)
            .on("postgres_changes", { event: "*", schema: "public", table: "notifications", filter: `user_id=eq.${currentUser.id}` }, () => void loadUnread(currentUser.id))
            .subscribe();
        } else setUnread(0);
      }).catch(() => { if (alive) setUser(null); });
      const result = supabase.auth.onAuthStateChange((_event, session) => {
        const currentUser = session?.user;
        if (alive) {
          setUser(currentUser ? { id: currentUser.id, email: currentUser.email, name: currentUser.user_metadata?.full_name ?? currentUser.user_metadata?.name, isAdmin: currentUser.app_metadata?.role === "admin" } : null);
          if (currentUser) void loadUnread(currentUser.id);
          else setUnread(0);
        }
      });
      authSubscription = result.data.subscription;
    } catch { setUser(null); }
    return () => { alive = false; authSubscription?.unsubscribe(); if (channel) void channel.unsubscribe(); };
  }, []);

  async function signOut() {
    const supabase = createClient();
    await supabase.auth.signOut();
    setUser(null);
    setUnread(0);
    setAccountOpen(false);
    setOpen(false);
    router.replace("/");
  }

  function search(event: React.FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const form = new FormData(event.currentTarget);
    router.push(`/search?q=${encodeURIComponent(String(form.get("q") ?? ""))}`);
  }

  const displayName = user?.name?.trim() || user?.email || "Your account";
  const initial = (user?.name?.trim()?.[0] || user?.email?.[0] || "U").toUpperCase();

  return <header className="site-header">
    <div className="header-main page-shell">
      <Link href="/" className="wordmark" aria-label="Marketplace home"><span className="wordmark-mark"><Gavel size={19} strokeWidth={2}/></span><span>BID<span className="wordmark-period">.</span></span></Link>
      <form className="header-search" onSubmit={search}><Search size={18}/><input name="q" placeholder="Search products, brands and categories" aria-label="Search marketplace"/><button type="submit">Search</button></form>
      <nav className="header-actions" aria-label="Main navigation">
        <Link href="/watchlist"><Heart size={17}/> <span>Watchlist</span></Link>
        <Link href="/messages"><MessageCircle size={17}/> <span>Messages</span></Link>
        {user && <Link className="notification-link" href="/notifications" aria-label={unread ? `Notifications, ${unread} unread` : "Notifications"}><Bell size={17}/><span>Notifications</span>{unread > 0 && <b className="notification-count">{unread > 99 ? "99+" : unread}</b>}</Link>}
        {user ? <div className="account-menu-wrap">
          <button className="account-menu-trigger" type="button" onClick={() => setAccountOpen(!accountOpen)} aria-expanded={accountOpen}><span className="account-avatar">{initial}</span><span className="account-trigger-label">{displayName}</span><ChevronDown size={14}/></button>
          {accountOpen && <div className="account-dropdown">
            <div className="account-dropdown-user"><strong>{displayName}</strong><small>{user.email}</small></div>
            <Link href="/account" onClick={() => setAccountOpen(false)}><UserRound size={15}/> Account overview</Link>
            <Link href="/account/bids" onClick={() => setAccountOpen(false)}><Gavel size={15}/> My Bids</Link>
            <Link href="/account/orders" onClick={() => setAccountOpen(false)}><Package size={15}/> Orders</Link>
            <Link href="/seller" onClick={() => setAccountOpen(false)}><Store size={15}/> Seller Workspace</Link>
            {user.isAdmin && <Link href="/admin/reports" onClick={() => setAccountOpen(false)}><ShieldCheck size={15}/> Admin reports</Link>}
            <button type="button" onClick={signOut}><LogOut size={15}/> Sign out</button>
          </div>}
        </div> : <Link href="/login" className="account-link"><UserRound size={17}/> <span>Sign in</span></Link>}
        <Link href="/sell" className="sell-header-link"><Store size={16}/> <span>+ Sell</span></Link>
      </nav>
      <button className="mobile-menu" onClick={() => setOpen(!open)} aria-label={open ? "Close menu" : "Open menu"}>{open ? <X/> : <Menu/>}</button>
    </div>
    <div className="category-bar"><nav className="page-shell category-nav"><Link href="/browse">Browse all</Link><Link href="/auctions">Auctions</Link><Link href="/auctions?sort=ending">Ending soon</Link><Link href="/browse?type=fixed">Buy now</Link><Link href="/how-it-works">How bidding works</Link></nav></div>
    {open && <nav className="mobile-drawer"><Link href="/browse" onClick={()=>setOpen(false)}>Browse all</Link><Link href="/auctions" onClick={()=>setOpen(false)}>Auctions</Link><Link href="/watchlist" onClick={()=>setOpen(false)}>Watchlist</Link><Link href="/messages" onClick={()=>setOpen(false)}>Messages</Link>{user && <Link href="/notifications" onClick={()=>setOpen(false)}>Notifications{unread > 0 ? ` (${unread})` : ""}</Link>}<Link href="/sell" onClick={()=>setOpen(false)}>+ Sell an item</Link>{user ? <>{user.isAdmin && <Link href="/admin/reports" onClick={()=>setOpen(false)}>Admin reports</Link>}<Link href="/account" onClick={()=>setOpen(false)}>My account</Link><button type="button" onClick={signOut}>Sign out</button></> : <Link href="/login" onClick={()=>setOpen(false)}>Sign in</Link>}</nav>}
  </header>;
}
