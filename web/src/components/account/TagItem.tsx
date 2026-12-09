"use client";

import type { Timestamp } from "firebase/firestore";
import Link from "next/link";
import { Icon } from "@/components/Icon";

export interface TagRow {
  id: string;
  label: string;
  status: "pending" | "active" | "revoked";
  /** Missing on tags made before QR codes existed: those are NFC. */
  kind?: "nfc" | "qr";
  writtenAt?: Timestamp;
  createdAt?: Timestamp;
}

const STATUS = {
  active: { label: "Active", cls: "bg-mint-pastel text-mint" },
  pending: { label: "Not finished", cls: "bg-peach-pastel text-peach" },
  revoked: { label: "Revoked", cls: "bg-line text-ink-muted" },
} as const;

export const fmtTime = (t?: Timestamp) =>
  t ? t.toDate().toLocaleString("en-IN", { day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" }) : "";

/**
 * One tag in "My tags". On phones the actions drop to their own row under the name, so the name is never
 * squeezed into a narrow column; from `sm` up everything sits on one line.
 */
export function TagItem({ tag, revoking, onRevoke }: { tag: TagRow; revoking: boolean; onRevoke: () => void }) {
  const isQr = tag.kind === "qr";
  const when = tag.writtenAt ? `Written ${fmtTime(tag.writtenAt)}` : isQr && tag.createdAt ? `Made ${fmtTime(tag.createdAt)}` : "";
  return (
    <li className="flex flex-col gap-3 border-b border-line py-4 last:border-0 sm:flex-row sm:items-center">
      <div className="flex min-w-0 flex-1 items-center gap-3">
        <span className={`flex size-10 shrink-0 items-center justify-center rounded-xl ${isQr ? "bg-lavender-pastel text-lavender" : "bg-sky-pastel text-sky"}`}>
          <Icon name={isQr ? "scan" : "nfc"} size={19} />
        </span>
        <div className="min-w-0 flex-1">
          <p className="flex min-w-0 items-center gap-2 font-semibold">
            <span className="truncate">{tag.label}</span>
            {isQr && <span className="shrink-0 rounded-md bg-lavender-pastel px-1.5 py-0.5 text-[10.5px] font-extrabold tracking-wide text-lavender">QR</span>}
          </p>
          {when && <p className="truncate text-[12.5px] text-ink-muted">{when}</p>}
        </div>
        <span className={`shrink-0 rounded-full px-2.5 py-1 text-xs font-bold ${STATUS[tag.status].cls}`}>{STATUS[tag.status].label}</span>
      </div>
      {tag.status === "active" && (
        <div className="flex gap-2 pl-[52px] sm:pl-0">
          <Link
            href={`/citizen/tags/${tag.id}/print`}
            className="mt-press flex h-10 flex-1 items-center justify-center rounded-full border border-line px-4 text-sm font-bold text-navy hover:bg-bg sm:h-9 sm:flex-none sm:text-xs"
            title={isQr ? "Print or save this QR code" : "Print a QR code with this tag's link"}
          >
            {isQr ? "Print" : "Print QR"}
          </Link>
          <button
            onClick={onRevoke}
            disabled={revoking}
            className="mt-press h-10 flex-1 rounded-full border border-rose-pastel px-4 text-sm font-bold text-rose disabled:opacity-50 sm:h-9 sm:flex-none sm:text-xs"
          >
            {revoking ? "Revoking…" : "Revoke"}
          </button>
        </div>
      )}
    </li>
  );
}
