"use client";

import { useCallback, useEffect, useState } from "react";
import { createClient } from "@/lib/supabase/client";
import { StatusPill } from "@/components/ui";

type ReportRow = {
  id: string; reporter_id: string; target_type: string; target_id: string;
  reason: string; details: string | null; status: string;
  resolution_note: string | null; created_at: string;
  profiles?: { display_name: string; username: string | null } | { display_name: string; username: string | null }[] | null;
  targetLabel?: string;
};
type TargetProfile = { id: string; display_name: string; username: string | null };
type TargetListing = { id: string; title: string; slug: string };
function relation<T>(value: T | T[] | null | undefined): T | undefined {
  return Array.isArray(value) ? value[0] : value ?? undefined;
}
function pretty(value: string) {
  return value.toLowerCase().replaceAll("_", " ").replace(/^./, char => char.toUpperCase());
}

export default function ReportModerationPage() {
  const [rows, setRows] = useState<ReportRow[]>([]);
  const [notes, setNotes] = useState<Record<string, string>>({});
  const [filter, setFilter] = useState("OPEN");
  const [message, setMessage] = useState("Checking administrator access…");
  const [admin, setAdmin] = useState(false);
  const [busy, setBusy] = useState<string | null>(null);

  const load = useCallback(async () => {
    const supabase = createClient();
    const { data: { user } } = await supabase.auth.getUser();
    if (user?.app_metadata?.role !== "admin") {
      setAdmin(false); setMessage("This workspace is restricted to marketplace administrators."); return;
    }
    setAdmin(true);
    let query = supabase.from("reports")
      .select("id,reporter_id,target_type,target_id,reason,details,status,resolution_note,created_at,profiles!reports_reporter_id_fkey(display_name,username)")
      .order("created_at", { ascending: false }).limit(100);
    if (filter !== "ALL") query = query.eq("status", filter);
    const { data, error } = await query;
    if (error) throw error;
    const reports = (data ?? []) as unknown as ReportRow[];
    const userIds = [...new Set(reports.filter(row => row.target_type === "USER").map(row => row.target_id))];
    const listingIds = [...new Set(reports.filter(row => row.target_type === "LISTING").map(row => row.target_id))];
    const [profiles, listings] = await Promise.all([
      userIds.length ? supabase.from("profiles").select("id,display_name,username").in("id", userIds) : Promise.resolve({ data: [] as TargetProfile[], error: null }),
      listingIds.length ? supabase.from("listings").select("id,title,slug").in("id", listingIds) : Promise.resolve({ data: [] as TargetListing[], error: null }),
    ]);
    if (profiles.error) throw profiles.error;
    if (listings.error) throw listings.error;
    const profileMap = new Map((profiles.data ?? []).map((row: TargetProfile) => [row.id, row]));
    const listingMap = new Map((listings.data ?? []).map((row: TargetListing) => [row.id, row]));
    setRows(reports.map(row => {
      const target = row.target_type === "USER" ? profileMap.get(row.target_id) : listingMap.get(row.target_id);
      let targetLabel = pretty(row.target_type) + " · " + row.target_id.slice(0, 8);
      if (row.target_type === "USER") targetLabel = target ? (target as TargetProfile).display_name : "Deleted or unavailable account";
      if (row.target_type === "LISTING") targetLabel = target ? (target as TargetListing).title : "Deleted or unavailable listing";
      return { ...row, targetLabel };
    }));
    setMessage(reports.length ? "" : "No reports in this queue.");
  }, [filter]);

  useEffect(() => { load().catch(error => setMessage(error instanceof Error ? error.message : "Reports could not be loaded.")); }, [load]);

  async function review(id: string, status: "REVIEWING" | "ACTIONED" | "DISMISSED") {
    const note = notes[id]?.trim() ?? "";
    if (status !== "REVIEWING" && !note) { setMessage("Add a resolution note before closing a report."); return; }
    setBusy(id); setMessage("");
    try {
      const supabase = createClient();
      const { error } = await supabase.rpc("admin_review_report", {
        p_report_id: id, p_status: status, p_resolution_note: note || null,
      });
      if (error) throw error;
      await load();
      setMessage(status === "REVIEWING" ? "Report moved into review." : "Report closed and audit log recorded.");
    } catch (error) {
      setMessage(error instanceof Error ? error.message : "Report could not be updated.");
    } finally { setBusy(null); }
  }

  return <main className="page-shell">
    <div className="page-heading">
      <span className="eyebrow">PLATFORM OPERATIONS</span>
      <h1>Reports</h1>
      <p>Review reports submitted by marketplace members. Closing a report records the moderation decision in the audit log.</p>
    </div>
    {admin && <div className="report-queue-toolbar">
      <label>Queue<select value={filter} onChange={event => setFilter(event.target.value)}>
        <option value="OPEN">New reports</option><option value="REVIEWING">Under review</option>
        <option value="ACTIONED">Actioned</option><option value="DISMISSED">Dismissed</option><option value="ALL">All reports</option>
      </select></label>
      <span>{rows.length} report{rows.length === 1 ? "" : "s"}</span>
    </div>}
    {admin && rows.map(row => <article className="moderation-card report-card" key={row.id}>
      <div className="report-card-top">
        <span className="eyebrow">{pretty(row.target_type)} · {pretty(row.reason)}</span>
        <span className={"report-status report-status-" + row.status.toLowerCase()}>{pretty(row.status)}</span>
      </div>
      <h2>{row.targetLabel}</h2>
      <p className="report-card-meta">Reported by {relation(row.profiles)?.display_name ?? "Marketplace member"} · {new Date(row.created_at).toLocaleString("en-PH", { dateStyle: "medium", timeStyle: "short" })}</p>
      {row.details && <p className="report-card-details">{row.details}</p>}
      {row.resolution_note && <p className="report-card-details"><strong>Previous note:</strong> {row.resolution_note}</p>}
      {!["ACTIONED", "DISMISSED"].includes(row.status) && <div className="report-review-controls">
        <textarea rows={2} maxLength={2000} value={notes[row.id] ?? ""} onChange={event => setNotes(current => ({ ...current, [row.id]: event.target.value }))} placeholder="Internal resolution note (required to close)"/>
        <div className="moderation-actions">
          <button className="button button-outline" disabled={busy === row.id} onClick={() => review(row.id, "REVIEWING")}>Mark reviewing</button>
          <button className="button button-dark" disabled={busy === row.id || !notes[row.id]?.trim()} onClick={() => review(row.id, "ACTIONED")}>Action report</button>
          <button className="button button-outline" disabled={busy === row.id || !notes[row.id]?.trim()} onClick={() => review(row.id, "DISMISSED")}>Dismiss</button>
        </div>
      </div>}
    </article>)}
    {message && <div className="empty-state">{message}</div>}
  </main>;
}
