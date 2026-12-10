"use client";

import { useState } from "react";
import { fmtDate } from "@/components/account/ui";
import { fileSize, openFile } from "@/lib/files";
import { RECORD_TYPE_LABELS, type MedicalEntry } from "@/server/core/records";

export type EntryRow = MedicalEntry & { id: string };

const TONE: Record<string, string> = {
  surgery: "bg-rose-pastel text-rose",
  diagnosis: "bg-peach-pastel text-peach",
  lab: "bg-sky-pastel text-sky",
  scan: "bg-sky-pastel text-sky",
  prescription: "bg-mint-pastel text-mint",
  vaccination: "bg-mint-pastel text-mint",
  other: "bg-line text-ink-muted",
  note: "bg-lavender-pastel text-lavender",
};

/** Medical history as a timeline, grouped by year. Used by the citizen's records page and the doctor's view. */
export function RecordList({ entries, onDelete }: { entries: EntryRow[]; onDelete?: (e: EntryRow) => void }) {
  const [fileError, setFileError] = useState<string | null>(null);
  const years = [...new Set(entries.map((e) => e.date.slice(0, 4)))];

  async function open(path: string) {
    setFileError(null);
    try {
      await openFile(path);
    } catch (e) {
      setFileError((e as Error).message || "Couldn't open that file.");
    }
  }

  return (
    <div className="flex flex-col gap-6">
      {fileError && <p role="alert" className="rounded-xl bg-peach-pastel p-3 text-sm text-peach">{fileError}</p>}
      {years.map((year) => (
        <div key={year} className="flex flex-col gap-3">
          <h3 className="font-heading text-sm font-extrabold tracking-wide text-ink-muted">{year}</h3>
          <ol className="flex flex-col gap-3 border-l-2 border-line pl-4">
            {entries
              .filter((e) => e.date.startsWith(year))
              .map((e) => (
                <li key={e.id} className={`relative rounded-2xl border p-4 ${e.type === "note" ? "border-lavender-pastel bg-lavender-pastel/40" : "border-line bg-white"}`}>
                  <span className="absolute top-5 -left-[23px] size-3 rounded-full border-2 border-white bg-periwinkle-strong" aria-hidden="true" />
                  <div className="flex flex-wrap items-center gap-2">
                    <span className={`rounded-full px-2.5 py-0.5 text-xs font-bold ${TONE[e.type] ?? TONE.other}`}>{RECORD_TYPE_LABELS[e.type] ?? e.type}</span>
                    <span className="text-xs text-ink-muted">{fmtDate(e.date)}</span>
                  </div>
                  <p className="mt-2 font-bold break-words">{e.title}</p>
                  {(e.hospital || e.authorName) && (
                    <p className="text-sm text-ink-muted">{[e.authorName, e.hospital].filter(Boolean).join(" · ")}</p>
                  )}
                  {e.notes && <p className="mt-2 text-sm whitespace-pre-wrap break-words text-ink">{e.notes}</p>}
                  {(e.fileRefs?.length ?? 0) > 0 && (
                    <div className="mt-3 flex flex-wrap gap-2">
                      {e.fileRefs!.map((f) => (
                        <button key={f.path} onClick={() => open(f.path)} className="flex max-w-full items-center gap-2 rounded-full border border-line bg-white px-3 py-1.5 text-xs font-bold text-navy hover:bg-bg">
                          <span className="truncate">{f.name}</span>
                          <span className="shrink-0 font-normal text-ink-muted">{fileSize(f.size)}</span>
                        </button>
                      ))}
                    </div>
                  )}
                  {onDelete && e.authorType === "citizen" && (
                    <button onClick={() => onDelete(e)} className="mt-3 text-xs font-bold text-rose">Delete</button>
                  )}
                </li>
              ))}
          </ol>
        </div>
      ))}
    </div>
  );
}
