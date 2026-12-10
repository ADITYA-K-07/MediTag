"use client";

import { collection, limit, onSnapshot, query, where, type Timestamp } from "firebase/firestore";
import { useEffect, useState } from "react";
import { useSession } from "@/components/auth/AuthProvider";
import { Icon, type IconName } from "@/components/Icon";
import { fmtDateTime, Notice, PageTitle, Panel, Spinner } from "@/components/account/ui";
import { db } from "@/lib/firebase/client";

interface Grant {
  id: string;
  doctorUid: string;
  doctorName?: string | null;
  doctorHospital?: string | null;
  tagId: string;
  grantedAt?: Timestamp;
  expiresAt: Timestamp;
}
interface Audit {
  id: string;
  actorUid: string;
  action: string;
  tagId?: string;
  timestamp?: Timestamp;
}
interface Scan {
  id: string;
  tagId: string;
  via?: "web" | "qr";
  scannedAt?: Timestamp;
}
interface Tag {
  id: string;
  label: string;
  kind?: "nfc" | "qr";
}

function useRows<T>(build: ((uid: string) => ReturnType<typeof query>) | null, uid: string | undefined) {
  const [rows, setRows] = useState<T[] | null>(null);
  useEffect(() => {
    if (!uid || !build) return;
    return onSnapshot(
      build(uid),
      (s) => setRows(s.docs.map((d) => ({ id: d.id, ...(d.data() as object) }) as T)),
      (e) => {
        console.error(e);
        setRows([]);
      },
    );
  }, [uid, build]);
  return rows;
}

// Equality filters only (no orderBy), so no composite Firestore indexes are needed; sorted here instead.
const grantsQ = (uid: string) => query(collection(db(), "accessGrants"), where("patientUid", "==", uid));
const auditQ = (uid: string) => query(collection(db(), "auditLogs"), where("targetUid", "==", uid), limit(300));
const scansQ = (uid: string) => query(collection(db(), "publicScans"), where("ownerUid", "==", uid), limit(300));
const tagsQ = (uid: string) => query(collection(db(), "tags"), where("ownerUid", "==", uid));

const ACTIONS: Record<string, { text: string; icon: IconName }> = {
  "access.granted": { text: "tapped your tag and got 24-hour access", icon: "nfc" },
  "record.viewed": { text: "opened your medical record", icon: "shield" },
  "file.viewed": { text: "opened one of your files", icon: "tag" },
  "note.added": { text: "added a note to your record", icon: "stethoscope" },
};

const ms = (t?: Timestamp) => (t ? t.toMillis() : 0);

/** Who has seen what: doctors with access right now, doctors' views and notes, and every tag or QR scan. */
export function AccessLog() {
  const { user } = useSession();
  const uid = user?.uid;
  const grants = useRows<Grant>(grantsQ, uid);
  const audits = useRows<Audit>(auditQ, uid);
  const scans = useRows<Scan>(scansQ, uid);
  const tags = useRows<Tag>(tagsQ, uid);
  const [now] = useState(() => Date.now());

  const doctorName = (doctorUid: string) => {
    const g = grants?.find((x) => x.doctorUid === doctorUid);
    return g?.doctorName ? `Dr ${g.doctorName}${g.doctorHospital ? `, ${g.doctorHospital}` : ""}` : "A verified doctor";
  };
  const tagLabel = (tagId: string) => {
    const t = tags?.find((x) => x.id === tagId);
    return t ? (t.kind === "qr" ? "your QR code" : `your ${t.label} tag`) : "a tag you no longer have";
  };

  const active = (grants ?? []).filter((g) => ms(g.expiresAt) > now).sort((a, b) => ms(b.expiresAt) - ms(a.expiresAt));
  const doctorEvents = (audits ?? []).filter((a) => ACTIONS[a.action]).sort((a, b) => ms(b.timestamp) - ms(a.timestamp));
  const scanEvents = [...(scans ?? [])].sort((a, b) => ms(b.scannedAt) - ms(a.scannedAt));

  return (
    <div className="mt-stagger flex flex-col gap-6">
      <PageTitle title="Access log" intro="Every time a doctor opens your record or someone scans your tag, it's listed here. You also get a notification for doctor access." />

      <Panel title="Doctors with access right now" hint="Access ends 24 hours after the doctor tapped your tag.">
        {grants === null ? (
          <Spinner />
        ) : active.length === 0 ? (
          <Notice tone="mint">No doctor can see your full record right now.</Notice>
        ) : (
          <ul className="flex flex-col">
            {active.map((g) => (
              <li key={g.id} className="flex items-center gap-3 border-b border-line py-3 last:border-0">
                <span className="flex size-10 shrink-0 items-center justify-center rounded-xl bg-lavender-pastel text-lavender"><Icon name="stethoscope" size={19} /></span>
                <div className="min-w-0 flex-1">
                  <p className="truncate font-semibold">{doctorName(g.doctorUid)}</p>
                  <p className="text-[12.5px] text-ink-muted">Until {fmtDateTime(g.expiresAt.toDate())}</p>
                </div>
              </li>
            ))}
          </ul>
        )}
      </Panel>

      <Panel title="Doctor activity">
        {audits === null ? (
          <Spinner />
        ) : doctorEvents.length === 0 ? (
          <p className="text-sm text-ink-muted">No doctor has opened your record yet.</p>
        ) : (
          <Timeline
            items={doctorEvents.map((a) => ({
              id: a.id,
              icon: ACTIONS[a.action].icon,
              text: `${doctorName(a.actorUid)} ${ACTIONS[a.action].text}`,
              when: a.timestamp?.toDate(),
            }))}
          />
        )}
      </Panel>

      <Panel title="Tag and QR scans" hint="Anyone who opened your emergency page from a tag link or QR code. Offline reads in the MediTag app aren't logged.">
        {scans === null ? (
          <Spinner />
        ) : scanEvents.length === 0 ? (
          <p className="text-sm text-ink-muted">No scans yet.</p>
        ) : (
          <Timeline
            items={scanEvents.map((s) => ({
              id: s.id,
              icon: s.via === "qr" ? "scan" : "nfc",
              text: `Someone opened ${tagLabel(s.tagId)} ${s.via === "qr" ? "via QR code" : "via the tag's link"}`,
              when: s.scannedAt?.toDate(),
            }))}
          />
        )}
      </Panel>
    </div>
  );
}

function Timeline({ items }: { items: { id: string; icon: IconName; text: string; when?: Date }[] }) {
  return (
    <ul className="flex flex-col">
      {items.map((i) => (
        <li key={i.id} className="flex items-start gap-3 border-b border-line py-3 last:border-0">
          <span className="mt-0.5 flex size-9 shrink-0 items-center justify-center rounded-xl bg-bg text-ink-muted"><Icon name={i.icon} size={17} /></span>
          <div className="min-w-0 flex-1">
            <p className="text-sm font-semibold break-words">{i.text}</p>
            <p className="text-[12.5px] text-ink-muted">{i.when ? fmtDateTime(i.when) : "Just now"}</p>
          </div>
        </li>
      ))}
    </ul>
  );
}
