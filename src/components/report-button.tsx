"use client";

import { useState } from "react";
import { useRouter } from "next/navigation";
import { createClient } from "@/lib/supabase/client";

type ReportTarget = "USER" | "LISTING";
const reasons = [
  ["PROHIBITED_ITEM", "Prohibited or restricted item"],
  ["COUNTERFEIT", "Counterfeit or imitation goods"],
  ["MISLEADING", "Misleading or inaccurate information"],
  ["SUSPECTED_SCAM", "Suspected scam or payment fraud"],
  ["HARASSMENT", "Harassment or abusive behavior"],
  ["SPAM", "Spam or repeated unwanted content"],
  ["IMPERSONATION", "Impersonation"],
  ["OTHER", "Something else"],
] as const;

export function ReportButton({ targetType, targetId, label = "Report", onTrigger }: {
  targetType: ReportTarget; targetId?: string; label?: string; onTrigger?: () => void;
}) {
  const router = useRouter();
  const [open, setOpen] = useState(false);
  const [reason, setReason] = useState<string>("SUSPECTED_SCAM");
  const [details, setDetails] = useState("");
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState("");

  async function submit(event: React.FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!targetId) return;
    setBusy(true);
    setMessage("");
    try {
      const supabase = createClient();
      const { data: { user } } = await supabase.auth.getUser();
      if (!user) { router.push("/login"); return; }
      const { error } = await supabase.rpc("submit_marketplace_report", {
        p_target_type: targetType, p_target_id: targetId,
        p_reason: reason, p_details: details.trim() || null,
      });
      if (error) throw error;
      setMessage("Thanks. Your report has been submitted for review.");
      setDetails("");
      window.setTimeout(() => setOpen(false), 1400);
    } catch (error) {
      setMessage(error instanceof Error ? error.message : "Your report could not be submitted.");
    } finally { setBusy(false); }
  }

  return <>
    <button type="button" className="button button-outline report-trigger" onClick={() => { onTrigger?.(); setOpen(true); }}>{label}</button>
    {open && <div className="report-overlay" role="presentation" onMouseDown={event => {
      if (event.target === event.currentTarget && !busy) setOpen(false);
    }}>
      <section className="report-dialog" role="dialog" aria-modal="true" aria-labelledby="report-title">
        <div className="report-dialog-heading">
          <div><span className="eyebrow">MARKETPLACE SAFETY</span><h2 id="report-title">Report {targetType === "LISTING" ? "this listing" : "this seller"}</h2></div>
          <button type="button" className="report-close" aria-label="Close report dialog" onClick={() => setOpen(false)} disabled={busy}>×</button>
        </div>
        <p>Tell us what is wrong. Reports are private and reviewed by the marketplace team.</p>
        <form onSubmit={submit}>
          <label className="report-field">Reason
            <select value={reason} onChange={event => setReason(event.target.value)}>
              {reasons.map(([value, title]) => <option value={value} key={value}>{title}</option>)}
            </select>
          </label>
          <label className="report-field">Additional details <span>(optional)</span>
            <textarea value={details} onChange={event => setDetails(event.target.value)} rows={4} maxLength={2000} placeholder="Share relevant details. Please don't include passwords or payment credentials."/>
          </label>
          <p className="report-privacy">Your identity is only visible to authorized marketplace administrators.</p>
          {message && <p className="form-message" role="status">{message}</p>}
          <div className="report-dialog-actions">
            <button type="button" className="button button-outline" onClick={() => setOpen(false)} disabled={busy}>Cancel</button>
            <button type="submit" className="button button-dark" disabled={busy}>{busy ? "Submitting…" : "Submit report"}</button>
          </div>
        </form>
      </section>
    </div>}
  </>;
}
