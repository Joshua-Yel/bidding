"use client";

import Link from "next/link";
import { useEffect, useState } from "react";
import { useRouter } from "next/navigation";
import { Search, Menu, Gavel, UserRound, Heart, Store, MessageCircle, ChevronDown, LogOut, Package, Bell, ShieldCheck, LayoutDashboard, X } from "lucide-react";
import { createClient } from "@/lib/supabase/client";
import { Dialog, DropdownMenu } from "@/components/ui";

type HeaderUser = { id: string; email?: string; name?: string; isAdmin?: boolean };

export function SiteHeader() {
  const [open, setOpen] = useState(false);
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
      <Link href="/" className="wordmark" aria-label="BID. marketplace home"><span>BID<span className="wordmark-period">.</span></span></Link>
      <form className="header-search" onSubmit={search}><Search size={17}/><input name="q" placeholder="Search products, brands and categories" aria-label="Search marketplace"/><button type="submit">Search</button></form>
      <nav className="header-actions" aria-label="Main navigation">
        <Link href="/watchlist"><Heart size={17}/><span>Watchlist</span></Link>
        <Link href="/messages"><MessageCircle size={17}/><span>Messages</span></Link>
        <Link className="notification-link" href="/notifications" aria-label={unread ? `Notifications, ${unread} unread` : "Notifications"}><Bell size={17}/><span>Notifications</span>{unread > 0 && <b className="notification-count">{unread > 99 ? "99+" : unread}</b>}</Link>
        {user ? <DropdownMenu.Root>
          <DropdownMenu.Trigger asChild><button className="account-menu-trigger" type="button"><span className="account-avatar">{initial}</span><span className="account-trigger-label">{displayName}</span><ChevronDown size={14}/></button></DropdownMenu.Trigger>
          <DropdownMenu.Content align="end" className="account-dropdown">
            <div className="account-dropdown-user"><strong>{displayName}</strong><small>{user.email}</small></div>
            <DropdownMenu.Item asChild><Link href="/account"><UserRound size={15}/>Account overview</Link></DropdownMenu.Item>
            <DropdownMenu.Item asChild><Link href="/account/bids"><Gavel size={15}/>My bids</Link></DropdownMenu.Item>
            <DropdownMenu.Item asChild><Link href="/account/orders"><Package size={15}/>Orders</Link></DropdownMenu.Item>
            <DropdownMenu.Item asChild><Link href="/seller"><Store size={15}/>Seller workspace</Link></DropdownMenu.Item>
            {user.isAdmin && <><DropdownMenu.Separator className="ui-menu-separator"/><DropdownMenu.Item asChild><Link href="/admin/listings"><LayoutDashboard size={15}/>Admin listings</Link></DropdownMenu.Item><DropdownMenu.Item asChild><Link href="/admin/reports"><ShieldCheck size={15}/>Admin reports</Link></DropdownMenu.Item></>}
            <DropdownMenu.Separator className="ui-menu-separator"/>
            <DropdownMenu.Item onSelect={(event) => { event.preventDefault(); void signOut(); }}><LogOut size={15}/>Sign out</DropdownMenu.Item>
          </DropdownMenu.Content>
        </DropdownMenu.Root> : <Link href="/login" className="account-link"><UserRound size={17}/><span>Sign in</span></Link>}
        <Link href="/sell" className="sell-header-link"><Store size={16}/><span>Sell</span></Link>
      </nav>
      <Dialog.Root open={open} onOpenChange={setOpen}>
        <Dialog.Trigger asChild><button className="mobile-menu" type="button" aria-label="Open navigation"><Menu size={21}/></button></Dialog.Trigger>
        <Dialog.Content className="mobile-navigation">
          <div className="mobile-navigation-head"><Link href="/" className="wordmark" onClick={() => setOpen(false)}>BID<span className="wordmark-period">.</span></Link><Dialog.Close asChild><button className="mobile-navigation-close" aria-label="Close navigation"><X size={20}/></button></Dialog.Close></div>
          <Dialog.Title className="sr-only">Marketplace navigation</Dialog.Title>
          <nav aria-label="Mobile navigation">
            <Dialog.Close asChild><Link href="/browse">Browse</Link></Dialog.Close>
            <Dialog.Close asChild><Link href="/auctions">Auctions</Link></Dialog.Close>
            <Dialog.Close asChild><Link href="/watchlist">Watchlist</Link></Dialog.Close>
            <Dialog.Close asChild><Link href="/messages">Messages</Link></Dialog.Close>
            <Dialog.Close asChild><Link href="/notifications">Notifications{unread > 0 ? ` (${unread})` : ""}</Link></Dialog.Close>
            <Dialog.Close asChild><Link href="/sell" className="mobile-sell-link">Sell</Link></Dialog.Close>
            {user ? <>
              <Dialog.Close asChild><Link href="/seller">Seller workspace</Link></Dialog.Close>
              <Dialog.Close asChild><Link href="/account">Account</Link></Dialog.Close>
              {user.isAdmin && <><Dialog.Close asChild><Link href="/admin/listings">Admin listings</Link></Dialog.Close><Dialog.Close asChild><Link href="/admin/reports">Admin reports</Link></Dialog.Close></>}
              <button type="button" className="mobile-signout" onClick={() => void signOut()}><LogOut size={15}/>Sign out</button>
            </> : <Dialog.Close asChild><Link href="/login">Sign in</Link></Dialog.Close>}
          </nav>
        </Dialog.Content>
      </Dialog.Root>
    </div>
    <div className="category-bar"><nav className="page-shell category-nav" aria-label="Categories"><Link href="/browse">Browse all</Link><Link href="/auctions">Auctions</Link><Link href="/auctions?sort=ending">Ending soon</Link><Link href="/browse?type=fixed">Buy now</Link><Link href="/how-it-works">How bidding works</Link></nav></div>
  </header>;
}
