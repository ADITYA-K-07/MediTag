"use client";

import { useCallback, useEffect, useState } from "react";
import { Icon } from "@/components/Icon";
import { RecordList, type EntryRow } from "@/components/account/RecordList";
import { Field, fmtDateTime, inputCls, Notice, PageTitle, Panel, primaryBtn, Spinner, textareaCls } from "@/components/account/ui";
import { callApi } from "@/lib/apiClient";
import { ageFrom } from "@/lib/doctors";
import type { EmergencyProfile } from "@/server/core/payload";

interface PatientRecord {
  profile: EmergencyProfile;
  entries: EntryRow[];
  expiresAt: number;
}

const SEX = { M: "Male", F: "Female", O: "Other" } as const;

/** A verified doctor's view of one patient: the full profile (cloud-only fields too), history and notes. */
export function PatientView({ patientUid }: { patientUid: string }) {
  const [record, setRecord] = useState<PatientRecord | null>(null);
  const [error, setError] = useState<string | null>(null);

  const load = useCallback(async () => {
    try {
      setRecord(await callApi<PatientRecord>(`/api/doctor/patients/${encodeURIComponent(patientUid)}`));
      setError(null);
    } catch (e) {
      setError((e as Error).message);
    }
  }, [patientUid]);

  useEffect(() => {
    // eslint-disable-next-line react-hooks/set-state-in-effect -- loads the record once the page opens
    load();
  }, [load]);

  if (error && !record) {
    return (
      <div className="flex flex-col gap-4">
        <PageTitle title="Patient record" back={{ href: "/doctor", label: "Your patients" }} />
        <Notice tone="peach" title="Can't open this record">{error}</Notice>
      </div>
    );
  }
  if (!record) return <Spinner />;

  const p = record.profile;
  const age = ageFrom(p.dob);
  const facts = [age !== null && `${age} years`, p.sex && SEX[p.sex], p.organDonor && "Organ donor"].filter(Boolean).join(" · ");
  const alerts = [
    ...(p.allergies ?? []).map((a) => ({ text: `Allergy: ${a}`, cls: "bg-rose-pastel text-rose" })),
    ...(p.conditions ?? []).map((c) => ({ text: c, cls: "bg-[#FFF1CC] text-[#7A5600]" })),
  ];

  return (
    <div className="mt-stagger flex flex-col gap-6">
      <div className="flex flex-col gap-3">
        <PageTitle title={p.name} back={{ href: "/doctor", label: "Your patients" }} intro={facts || undefined} />
        <p className="flex w-fit items-center gap-2 rounded-full bg-lavender-pastel px-3 py-1.5 text-xs font-bold text-lavender">
          <Icon name="lock" size={14} /> Your access ends {fmtDateTime(new Date(record.expiresAt))}. This view is logged.
        </p>
      </div>

      <div className="grid gap-5 sm:grid-cols-[minmax(0,1fr)_minmax(0,1.4fr)]">
        <section className="flex flex-col justify-between rounded-[28px] bg-navy p-6 text-white">
          <span className="text-sm font-semibold opacity-80">Blood group</span>
          <span className="mt-3 font-heading text-[56px] leading-none font-extrabold tracking-tight">{p.bloodGroup ?? "—"}</span>
        </section>
        <Panel title="Critical alerts">
          {alerts.length === 0 ? (
            <p className="text-sm text-ink-muted">No allergies or conditions recorded.</p>
          ) : (
            <div className="flex flex-wrap gap-2">
              {alerts.map((a) => <span key={a.text} className={`rounded-xl px-3 py-2 text-[13px] font-bold ${a.cls}`}>{a.text}</span>)}
            </div>
          )}
          {(p.medications?.length ?? 0) > 0 && (
            <div>
              <p className="text-[12px] font-bold tracking-wide text-ink-muted uppercase">Medicines</p>
              <ul className="mt-1 list-disc pl-5 text-sm">{p.medications!.map((m) => <li key={m}>{m}</li>)}</ul>
            </div>
          )}
        </Panel>
      </div>

      {(p.emergencyContacts?.length ?? 0) > 0 && (
        <Panel title="Emergency contacts">
          <ul className="flex flex-col">
            {p.emergencyContacts!.map((c) => (
              <li key={c.phone} className="flex items-center gap-3 border-b border-line py-3 last:border-0">
                <div className="min-w-0 flex-1">
                  <p className="truncate font-semibold">{c.name}{c.relation ? ` · ${c.relation}` : ""}</p>
                  <p className="text-[12.5px] text-ink-muted">{c.phone}</p>
                </div>
                <a href={`tel:${c.phone}`} className="mt-press flex h-10 shrink-0 items-center gap-2 rounded-full bg-mint px-4 text-sm font-bold text-white">
                  <Icon name="phone" size={16} /> Call
                </a>
              </li>
            ))}
          </ul>
        </Panel>
      )}

      <AddNote patientUid={patientUid} onAdded={load} />

      <Panel title="Medical history" hint={`${record.entries.length} record${record.entries.length === 1 ? "" : "s"}, newest first`}>
        {record.entries.length === 0 ? <p className="text-sm text-ink-muted">The patient hasn&apos;t added any records.</p> : <RecordList entries={record.entries} />}
      </Panel>
    </div>
  );
}

function AddNote({ patientUid, onAdded }: { patientUid: string; onAdded: () => void }) {
  const [title, setTitle] = useState("");
  const [text, setText] = useState("");
  const [busy, setBusy] = useState(false);
  const [msg, setMsg] = useState<{ tone: "mint" | "peach"; text: string } | null>(null);

  async function save(e: React.FormEvent) {
    e.preventDefault();
    setBusy(true);
    setMsg(null);
    try {
      await callApi(`/api/doctor/patients/${encodeURIComponent(patientUid)}/notes`, { title, text });
      setTitle("");
      setText("");
      setMsg({ tone: "mint", text: "Note added. The patient has been told." });
      onAdded();
    } catch (err) {
      setMsg({ tone: "peach", text: (err as Error).message });
    } finally {
      setBusy(false);
    }
  }

  return (
    <Panel title="Add a clinical note" hint="Saved to the patient's history with your name. It can't be edited later.">
      <form onSubmit={save} className="flex flex-col gap-3">
        <Field label="Title" htmlFor="ntitle">
          <input id="ntitle" value={title} onChange={(e) => setTitle(e.target.value)} maxLength={80} placeholder="e.g. Treated for road accident, fracture left arm" className={inputCls} />
        </Field>
        <Field label="Note" htmlFor="ntext">
          <textarea id="ntext" value={text} onChange={(e) => setText(e.target.value)} maxLength={2000} placeholder="Findings, treatment, medicines given…" className={textareaCls} />
        </Field>
        {msg && <Notice tone={msg.tone}>{msg.text}</Notice>}
        <button disabled={busy || !title.trim() || !text.trim()} className={`${primaryBtn} w-full sm:w-fit`}>{busy ? "Saving…" : "Add note"}</button>
      </form>
    </Panel>
  );
}
