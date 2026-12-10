"use client";

import { collection, limit, onSnapshot, orderBy, query, type Timestamp } from "firebase/firestore";
import { useEffect, useState } from "react";
import { useSession } from "@/components/auth/AuthProvider";
import { dangerBtn, fmtDateTime, Notice, PageTitle, Panel, primaryBtn, secondaryBtn, Spinner } from "@/components/account/ui";
import { callApi } from "@/lib/apiClient";
import type { DoctorApplication } from "@/lib/doctors";
import { openFile } from "@/lib/files";
import { db } from "@/lib/firebase/client";

type DoctorRow = DoctorApplication & { id: string };
interface AuditRow {
  id: string;
  actorUid: string;
  action: string;
  targetUid?: string;
  tagId?: string;
  extra?: Record<string, unknown>;
  timestamp?: Timestamp;
}

const ACTION_LABELS: Record<string, string> = {
  "access.granted": "Doctor got 24 h access",
  "access.denied": "Doctor access refused",
  "record.viewed": "Doctor viewed a record",
  "file.viewed": "Doctor opened a file",
  "note.added": "Doctor added a note",
  "doctor.approved": "Doctor approved",
  "doctor.rejected": "Doctor rejected",
  "tag.activated": "Tag programmed",
  "tag.rewritten": "Tag updated",
  "tag.revoked": "Tag revoked",
  "tag.qrCreated": "QR code made",
  "account.deleted": "Account deleted",
  "admin.granted": "Admin role given",
};

/** /admin: approve or reject doctors, and watch the audit log. Admin role only (custom claim). */
export function AdminHome() {
  const { role } = useSession();
  const [doctors, setDoctors] = useState<DoctorRow[] | null>(null);
  const [audit, setAudit] = useState<AuditRow[] | null>(null);
  const [busy, setBusy] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (role !== "admin") return;
    const unDoctors = onSnapshot(
      collection(db(), "doctors"),
      (s) => setDoctors(s.docs.map((d) => ({ id: d.id, ...d.data() }) as DoctorRow)),
      (e) => setError(e.message),
    );
    const unAudit = onSnapshot(
      query(collection(db(), "auditLogs"), orderBy("timestamp", "desc"), limit(60)),
      (s) => setAudit(s.docs.map((d) => ({ id: d.id, ...d.data() }) as AuditRow)),
      (e) => setError(e.message),
    );
    return () => {
      unDoctors();
      unAudit();
    };
  }, [role]);

  if (role !== "admin") {
    return (
      <div className="flex flex-col gap-4">
        <PageTitle title="Admin" />
        <Notice tone="peach" title="Admins only">
          This account isn&apos;t an admin. If you just ran <code>npm run make-admin</code> for it, log out and log in again.
        </Notice>
      </div>
    );
  }

  async function review(d: DoctorRow, approve: boolean) {
    let reason: string | null = null;
    if (!approve) {
      reason = prompt(`Why are you rejecting Dr ${d.name}? They will see this.`, "Registration number couldn't be verified with the council.");
      if (!reason?.trim()) return;
    } else if (!confirm(`Approve Dr ${d.name} (${d.council}, ${d.registrationNumber})? They'll be able to open records after tapping a patient's tag.`)) {
      return;
    }
    setBusy(d.id);
    setError(null);
    try {
      await callApi(`/api/admin/doctors/${d.id}/review`, { approve, reason });
    } catch (e) {
      setError((e as Error).message);
    } finally {
      setBusy(null);
    }
  }

  async function viewLicence(path: string) {
    try {
      await openFile(path);
    } catch (e) {
      setError((e as Error).message);
    }
  }

  const ms = (t?: { toDate(): Date }) => (t ? t.toDate().getTime() : 0);
  const pending = (doctors ?? []).filter((d) => d.status === "pending").sort((a, b) => ms(a.submittedAt) - ms(b.submittedAt));
  const reviewed = (doctors ?? []).filter((d) => d.status !== "pending").sort((a, b) => ms(b.reviewedAt) - ms(a.reviewedAt));

  return (
    <div className="mt-stagger flex flex-col gap-6">
      <PageTitle title="Admin" intro="Check each doctor's council registration before approving. Approved doctors can open records only after tapping a patient's tag." />
      {error && <Notice tone="peach">{error}</Notice>}

      <Panel title="Doctors waiting" hint={doctors ? `${pending.length} to review` : undefined}>
        {doctors === null ? (
          <Spinner />
        ) : pending.length === 0 ? (
          <Notice tone="mint">Nothing to review.</Notice>
        ) : (
          <ul className="flex flex-col gap-3">
            {pending.map((d) => (
              <li key={d.id} className="flex flex-col gap-3 rounded-2xl border border-line p-4">
                <div className="min-w-0">
                  <p className="font-bold">Dr {d.name}</p>
                  <p className="text-sm text-ink-muted">{d.council} · Reg. no. <b className="text-navy">{d.registrationNumber}</b></p>
                  <p className="text-sm text-ink-muted">{[d.specialty, d.hospital].filter(Boolean).join(" · ")}</p>
                  {d.submittedAt && <p className="text-xs text-ink-muted">Sent {fmtDateTime(d.submittedAt.toDate())}</p>}
                </div>
                <div className="flex flex-col gap-2 sm:flex-row">
                  {d.licencePath && <button onClick={() => viewLicence(d.licencePath)} className={secondaryBtn}>View certificate</button>}
                  <button onClick={() => review(d, true)} disabled={busy === d.id} className={primaryBtn}>Approve</button>
                  <button onClick={() => review(d, false)} disabled={busy === d.id} className={dangerBtn}>Reject</button>
                </div>
              </li>
            ))}
          </ul>
        )}
      </Panel>

      <Panel title="Reviewed doctors">
        {reviewed.length === 0 ? (
          <p className="text-sm text-ink-muted">None yet.</p>
        ) : (
          <ul className="flex flex-col">
            {reviewed.map((d) => (
              <li key={d.id} className="flex flex-wrap items-center gap-x-3 gap-y-1 border-b border-line py-3 last:border-0">
                <span className="min-w-0 flex-1 truncate font-semibold">Dr {d.name} <span className="font-normal text-ink-muted">· {d.registrationNumber}</span></span>
                <span className={`rounded-full px-2.5 py-1 text-xs font-bold ${d.status === "verified" ? "bg-mint-pastel text-mint" : "bg-peach-pastel text-peach"}`}>
                  {d.status === "verified" ? "Verified" : "Rejected"}
                </span>
                {d.status === "verified" && (
                  <button onClick={() => review(d, false)} disabled={busy === d.id} className="text-xs font-bold text-rose">Revoke</button>
                )}
              </li>
            ))}
          </ul>
        )}
      </Panel>

      <Panel title="Audit log" hint="Latest 60 events. User ids are shortened.">
        {audit === null ? (
          <Spinner />
        ) : (
          <ul className="flex flex-col">
            {audit.map((a) => (
              <li key={a.id} className="flex flex-col border-b border-line py-2.5 last:border-0 sm:flex-row sm:items-center sm:gap-3">
                <span className="w-36 shrink-0 text-xs text-ink-muted">{a.timestamp ? fmtDateTime(a.timestamp.toDate()) : "now"}</span>
                <span className={`text-sm font-semibold ${a.action.includes("denied") || a.action.includes("deleted") ? "text-rose" : ""}`}>{ACTION_LABELS[a.action] ?? a.action}</span>
                <span className="truncate text-xs text-ink-muted sm:ml-auto">
                  by {a.actorUid.slice(0, 8)}{a.targetUid ? ` → ${a.targetUid.slice(0, 8)}` : ""}{a.tagId ? ` · tag ${a.tagId.slice(0, 6)}…` : ""}
                  {typeof a.extra?.reason === "string" ? ` · ${a.extra.reason}` : ""}
                </span>
              </li>
            ))}
          </ul>
        )}
      </Panel>
    </div>
  );
}
