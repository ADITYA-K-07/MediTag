"use client";

import { addDoc, collection, deleteDoc, doc, onSnapshot, serverTimestamp } from "firebase/firestore";
import { useEffect, useState } from "react";
import { useSession } from "@/components/auth/AuthProvider";
import { Icon } from "@/components/Icon";
import { RecordList, type EntryRow } from "@/components/account/RecordList";
import { dangerBtn, Field, inputCls, Notice, PageTitle, Panel, primaryBtn, secondaryBtn, Spinner, textareaCls, todayIso } from "@/components/account/ui";
import { ACCEPTED_FILES, fileSize, uploadFile } from "@/lib/files";
import { db } from "@/lib/firebase/client";
import { byDateDesc, CITIZEN_RECORD_TYPES, entryProblems, MAX_FILES_PER_ENTRY, RECORD_TYPE_LABELS, type FileRef, type RecordType } from "@/server/core/records";

/** The citizen's medical history: their own entries (with files) and notes added by doctors. */
export function Records() {
  const { user } = useSession();
  const [entries, setEntries] = useState<EntryRow[] | null>(null);
  const [adding, setAdding] = useState(false);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (!user) return;
    return onSnapshot(
      collection(db(), "medicalRecords", user.uid, "entries"),
      (snap) => setEntries(snap.docs.map((d) => ({ id: d.id, ...d.data() }) as EntryRow).sort(byDateDesc)),
      (e) => {
        console.error(e);
        setError("Couldn't load your records. Check your connection.");
        setEntries([]);
      },
    );
  }, [user]);

  async function remove(entry: EntryRow) {
    if (!user || !confirm(`Delete "${entry.title}" from your records? This can't be undone.`)) return;
    try {
      await deleteDoc(doc(db(), "medicalRecords", user.uid, "entries", entry.id));
    } catch (e) {
      console.error(e);
      setError("Couldn't delete that record. Try again.");
    }
  }

  return (
    <div className="mt-stagger flex flex-col gap-6">
      <PageTitle
        title="Medical records"
        intro="Your history for doctors: surgeries, diagnoses, reports and prescriptions. Only you can see it, plus a verified doctor for 24 hours after they tap your tag. You get a notification each time."
      />

      {adding ? (
        <AddEntry onDone={() => setAdding(false)} />
      ) : (
        <button onClick={() => setAdding(true)} className={`${primaryBtn} w-full sm:w-fit`}>
          <span className="text-xl leading-none">+</span> Add a record
        </button>
      )}

      {error && <Notice tone="peach">{error}</Notice>}

      <Panel title="Your history" hint={entries ? `${entries.length} record${entries.length === 1 ? "" : "s"}` : undefined}>
        {entries === null ? (
          <Spinner />
        ) : entries.length === 0 ? (
          <Notice tone="sky">No records yet. Add your past surgeries, long-term conditions and recent reports, so a doctor in an emergency knows your history.</Notice>
        ) : (
          <RecordList entries={entries} onDelete={remove} />
        )}
      </Panel>
    </div>
  );
}

function AddEntry({ onDone }: { onDone: () => void }) {
  const { user } = useSession();
  const [type, setType] = useState<RecordType>("diagnosis");
  const [title, setTitle] = useState("");
  const [date, setDate] = useState("");
  const [hospital, setHospital] = useState("");
  const [notes, setNotes] = useState("");
  const [files, setFiles] = useState<File[]>([]);
  const [status, setStatus] = useState<string | null>(null);
  const [problems, setProblems] = useState<string[]>([]);

  function addFiles(list: FileList | null) {
    const picked = Array.from(list ?? []);
    const tooBig = picked.find((f) => f.size > 20 * 1024 * 1024);
    if (tooBig) return setProblems([`${tooBig.name} is over 20 MB.`]);
    setProblems([]);
    setFiles((f) => [...f, ...picked].slice(0, MAX_FILES_PER_ENTRY));
  }

  async function save(e: React.FormEvent) {
    e.preventDefault();
    if (!user) return;
    const draft = { type, title, date, hospital: hospital.trim() || undefined, notes: notes.trim() || undefined };
    const found = entryProblems(draft, todayIso());
    setProblems(found);
    if (found.length) return;
    try {
      const fileRefs: FileRef[] = [];
      for (const [i, f] of files.entries()) {
        setStatus(`Uploading ${i + 1} of ${files.length}: ${f.name}…`);
        fileRefs.push(await uploadFile(f));
      }
      setStatus("Saving…");
      await addDoc(collection(db(), "medicalRecords", user.uid, "entries"), {
        ...draft,
        title: title.trim(),
        fileRefs,
        authorType: "citizen",
        authorId: user.uid,
        createdAt: serverTimestamp(),
      });
      onDone();
    } catch (err) {
      console.error(err);
      setStatus(null);
      setProblems([(err as Error).message || "Couldn't save. Try again."]);
    }
  }

  const busy = status !== null;
  return (
    <Panel title="Add a record" hint="Everything here stays in the cloud. Nothing goes on your tag.">
      <form onSubmit={save} className="flex flex-col gap-4">
        <Field label="What is it?">
          <div className="flex flex-wrap gap-2" role="radiogroup">
            {CITIZEN_RECORD_TYPES.map((t) => (
              <button
                key={t}
                type="button"
                role="radio"
                aria-checked={type === t}
                onClick={() => setType(t)}
                className={`h-10 rounded-full border px-4 text-sm font-semibold transition-colors ${type === t ? "border-navy bg-navy text-white" : "border-line bg-white text-navy"}`}
              >
                {RECORD_TYPE_LABELS[t]}
              </button>
            ))}
          </div>
        </Field>
        <div className="grid gap-4 sm:grid-cols-[2fr_1fr]">
          <Field label="Title" htmlFor="title">
            <input id="title" value={title} onChange={(e) => setTitle(e.target.value)} maxLength={80} placeholder="e.g. Appendix removed" className={inputCls} />
          </Field>
          <Field label="Date" htmlFor="date">
            <input id="date" type="date" value={date} max={todayIso()} onChange={(e) => setDate(e.target.value)} className={inputCls} />
          </Field>
        </div>
        <Field label="Hospital or clinic (optional)" htmlFor="hospital">
          <input id="hospital" value={hospital} onChange={(e) => setHospital(e.target.value)} maxLength={80} placeholder="e.g. AIIMS Delhi" className={inputCls} />
        </Field>
        <Field label="Notes (optional)" htmlFor="notes">
          <textarea id="notes" value={notes} onChange={(e) => setNotes(e.target.value)} maxLength={2000} placeholder="Doctor, results, follow-up…" className={textareaCls} />
        </Field>
        <Field label="Files (optional)" hint={`PDF or photos, up to ${MAX_FILES_PER_ENTRY} files, 20 MB each. Stored privately.`}>
          {files.length > 0 && (
            <ul className="flex flex-col gap-2">
              {files.map((f, i) => (
                <li key={`${f.name}-${i}`} className="flex items-center gap-3 rounded-xl bg-bg px-3 py-2 text-sm">
                  <Icon name="tag" size={16} className="shrink-0 text-ink-muted" />
                  <span className="min-w-0 flex-1 truncate">{f.name}</span>
                  <span className="shrink-0 text-xs text-ink-muted">{fileSize(f.size)}</span>
                  <button type="button" onClick={() => setFiles((all) => all.filter((_, j) => j !== i))} className="shrink-0 text-xs font-bold text-rose" disabled={busy}>
                    Remove
                  </button>
                </li>
              ))}
            </ul>
          )}
          {files.length < MAX_FILES_PER_ENTRY && (
            <label className={`${secondaryBtn} w-full cursor-pointer sm:w-fit`}>
              Attach a file
              <input type="file" accept={ACCEPTED_FILES} multiple className="sr-only" onChange={(e) => addFiles(e.target.files)} disabled={busy} />
            </label>
          )}
        </Field>
        {problems.length > 0 && (
          <Notice tone="peach">
            <ul className="list-disc pl-4">{problems.map((p) => <li key={p}>{p}</li>)}</ul>
          </Notice>
        )}
        <div className="flex flex-col gap-3 sm:flex-row sm:items-center">
          <button disabled={busy} className={primaryBtn}>{busy ? "Saving…" : "Save record"}</button>
          <button type="button" onClick={onDone} disabled={busy} className={dangerBtn}>Cancel</button>
          {status && <p className="text-sm text-ink-muted" aria-live="polite">{status}</p>}
        </div>
      </form>
    </Panel>
  );
}
