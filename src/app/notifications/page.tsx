"use client";

import Link from "next/link";
import { useCallback, useEffect, useState } from "react";
import { Bell, CheckCheck, Circle, Inbox, Gavel, PackageCheck, MessageCircle, ShieldCheck, Tag } from "lucide-react";
import { createClient } from "@/lib/supabase/client";

type NotificationRow = {
  id: string;
  type: string;
  title: string;
  body: string;
  action_url: string | null;
  read_at: string | null;
  created_at: string;
};

function NotificationIcon({ type }: { type: string }) {\n  if (["NEW_BID", "OUTBID", "AUCTION_WON"].includes(type)) return <Gavel size={17}/>;\n  if (["ORDER_CREATED", "ORDER_STATUS", "PAYMENT_RECEIVED"].includes(type)) return <PackageCheck size={17}/>;\n  if (type === "NEW_MESSAGE") return <MessageCircle size={17}/>;\n  if (type.includes("REVIEW") || type.includes("REPORT")) return <ShieldCheck size={17}/>;\n  if (type.includes("OFFER") || type.includes("SUCCESSOR")) return <Tag size={17}/>;\n  return <Bell size={17}/>;\n}\n\nfunction timeLabel(value: string) {
  return new Intl.DateTimeFormat("en-PH", { dateStyle: "medium", timeStyle: "short" }).format(new Date(value));
}

export default function NotificationsPage() {
  const [rows, setRows] = useState<NotificationRow[]>([]);
  const [loading, setLoading] = useState(true);
  const [message, setMessage] = useState("");
  const [userId, setUserId] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  const load = useCallback(async (id: string) => {
    const supabase = createClient();
    const { data, error } = await supabase.from("notifications")
      .select("id,type,title,body,action_url,read_at,created_at")
      .eq("user_id", id)
      .order("created_at", { ascending: false })
      .limit(100);
    if (error) setMessage(error.message);
    else { setRows((data ?? []) as NotificationRow[]); setMessage(""); }
    setLoading(false);
  }, []);

  useEffect(() => {
    let active = true;
    let channel: ReturnType<ReturnType<typeof createClient>["channel"]> | undefined;
    let supabase: ReturnType<typeof createClient> | undefined;
    try {
      supabase = createClient();
      supabase.auth.getSession().then(({ data }) => {
        if (!active) return;
        const id = data.session?.user.id;
        if (!id) { setMessage("Sign in to view your notifications."); setLoading(false); return; }
        setUserId(id);
        void load(id);
        channel = supabase!.channel(`notifications-page-${id}`)
          .on("postgres_changes", { event: "*", schema: "public", table: "notifications", filter: `user_id=eq.${id}` }, () => void load(id))
          .subscribe();
      }).catch(() => { if (active) { setMessage("Could not verify your session. Please sign in again."); setLoading(false); } });
    } catch { setMessage("Connect Supabase to view notifications."); setLoading(false); }
    return () => { active = false; if (channel && supabase) void supabase.removeChannel(channel); };
  }, [load]);

  async function markRead(id: string) {
    if (!userId) return;
    const supabase = createClient();
    const { error } = await supabase.from("notifications").update({ read_at: new Date().toISOString() }).eq("id", id).eq("user_id", userId).is("read_at", null);
    if (error) setMessage(error.message);
    else setRows(current => current.map(row => row.id === id ? { ...row, read_at: new Date().toISOString() } : row));
  }

  async function markAllRead() {
    if (!userId) return;
    setBusy(true);
    const readAt = new Date().toISOString();
    const supabase = createClient();
    const { error } = await supabase.from("notifications").update({ read_at: readAt }).eq("user_id", userId).is("read_at", null);
    if (error) setMessage(error.message);
    else setRows(current => current.map(row => ({ ...row, read_at: row.read_at ?? readAt })));
    setBusy(false);
  }

  const unread = rows.filter(row => !row.read_at).length;

  return <main className="page-shell notifications-page">
    <div className="page-heading notification-heading">
      <div><span className="eyebrow">YOUR ACTIVITY</span><h1>Notifications</h1><p>Stay up to date with bids, offers, orders and messages.</p></div>
      {unread > 0 && <button className="button button-dark" type="button" onClick={markAllRead} disabled={busy}><CheckCheck size={16}/>{busy ? "Updating…" : "Mark all as read"}</button>}
    </div>
    {loading ? <div className="empty-state">Loading notifications…</div> : !userId ? <div className="empty-state">{message}<p><Link className="text-link" href="/login">Sign in</Link></p></div> : rows.length ? <section className="notification-list" aria-label="Notifications">
      {rows.map(row => <article className={`notification-item ${row.read_at ? "is-read" : "is-unread"}`} key={row.id}>
        <span className="notification-icon"><NotificationIcon type={row.type}/></span>
        <div className="notification-copy">
          <div className="notification-title-row"><strong>{row.title}</strong>{!row.read_at && <span className="unread-label"><Circle size={7} fill="currentColor"/> New</span>}</div>
          <p>{row.body}</p>
          <time dateTime={row.created_at}>{timeLabel(row.created_at)}</time>
          <div className="notification-actions">
            <Link className="ui-button ui-button-dark ui-button-sm" href={row.action_url?.startsWith("/") ? row.action_url : "/account"} onClick={() => { if (!row.read_at) void markRead(row.id); }}>View details</Link>
            {!row.read_at && <button className="notification-mark-read" type="button" onClick={() => void markRead(row.id)}>Mark as read</button>}
          </div>
        </div>
      </article>)}
    </section> : <div className="empty-state notification-empty"><Inbox size={27}/><strong>You’re all caught up</strong><span>New bid, offer, order and message updates will appear here.</span><Link className="text-link" href="/browse">Explore listings</Link></div>}
    {message && rows.length > 0 && <p className="form-message">{message}</p>}
  </main>;
}
