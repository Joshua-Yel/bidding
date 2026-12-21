"use client";

import { useState } from "react";
import { useRouter } from "next/navigation";
import { createClient } from "@/lib/supabase/client";
import { Button, Dialog, Field, Select, Textarea } from "@/components/ui";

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

  return <Dialog.Root open={open} onOpenChange={setOpen}>
    <Dialog.Trigger asChild><button type="button" className="report-trigger" onClick={() => onTrigger?.()}>{label}</button></Dialog.Trigger>
    <Dialog.Content className="report-dialog">
      <div className="report-dialog-heading"><div><span className="eyebrow">MARKETPLACE SAFETY</span><Dialog.Title>Report {targetType === "LISTING" ? "this listing" : "this seller"}</Dialog.Title></div><Dialog.Close asChild><button type="button" className="report-close" aria-label="Close report dialog" disabled={busy}>×</button></Dialog.Close></div>
      <Dialog.Description>Tell us what is wrong. Reports are private and reviewed by the marketplace team.</Dialog.Description>
      <form onSubmit={submit}>
        <Field label="Reason" htmlFor={`report-reason-${targetType}`} required><Select id={`report-reason-${targetType}`} value={reason} onChange={event => setReason(event.target.value)}>{reasons.map(([value, title]) => <option value={value} key={value}>{title}</option>)}</Select></Field>
        <Field label="Additional details" htmlFor={`report-details-${targetType}`} help="Optional. Please do not include passwords or payment credentials."><Textarea id={`report-details-${targetType}`} value={details} onChange={event => setDetails(event.target.value)} rows={4} maxLength={2000} placeholder="Share relevant details."/></Field>
        <p className="report-privacy">Your identity is only visible to authorized marketplace administrators.</p>
        {message && <p className="form-message" role="status">{message}</p>}
        <div className="report-dialog-actions"><Dialog.Close asChild><Button variant="secondary" type="button" disabled={busy}>Cancel</Button></Dialog.Close><Button variant="dark" type="submit" disabled={busy} loading={busy}>{busy ? "Submitting…" : "Submit report"}</Button></div>
      </form>
    </Dialog.Content>
  </Dialog.Root>;
}
