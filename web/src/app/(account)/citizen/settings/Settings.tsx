"use client";

import { collection, doc, getDoc, getDocs, query, where } from "firebase/firestore";
import { useRouter } from "next/navigation";
import { useState } from "react";
import { signOut, useSession } from "@/components/auth/AuthProvider";
import { dangerBtn, inputCls, Notice, PageTitle, Panel, secondaryBtn } from "@/components/account/ui";
import { callApi } from "@/lib/apiClient";
import { db } from "@/lib/firebase/client";
import { keepsSignedIn } from "@/lib/session";

/** DPDP Act rights: download everything we hold about you, or delete it all. */
export function Settings() {
  const { user } = useSession();
  const router = useRouter();
  const [exporting, setExporting] = useState(false);
  const [confirmText, setConfirmText] = useState("");
  const [deleting, setDeleting] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [kept] = useState(() => (typeof window === "undefined" ? false : keepsSignedIn()));

  async function download() {
    if (!user) return;
    setExporting(true);
    setError(null);
    try {
      const uid = user.uid;
      const rows = async (q: Parameters<typeof getDocs>[0]) => (await getDocs(q)).docs.map((d) => ({ id: d.id, ...(d.data() as object) }));
      const data = {
        exportedAt: new Date().toISOString(),
        account: { uid, phone: user.phoneNumber, ...(await getDoc(doc(db(), "users", uid))).data() },
        emergencyProfile: (await getDoc(doc(db(), "emergencyProfiles", uid))).data() ?? null,
        medicalRecords: await rows(collection(db(), "medicalRecords", uid, "entries")),
        tags: await rows(query(collection(db(), "tags"), where("ownerUid", "==", uid))),
        doctorAccess: await rows(query(collection(db(), "accessGrants"), where("patientUid", "==", uid))),
        scans: await rows(query(collection(db(), "publicScans"), where("ownerUid", "==", uid))),
        notifications: await rows(collection(db(), "users", uid, "notifications")),
        note: "Files attached to records are listed by name under medicalRecords[].fileRefs. Open them from the Records page to download them.",
      };
      const blob = new Blob([JSON.stringify(data, (_k, v) => (v && typeof v === "object" && "toDate" in v ? v.toDate().toISOString() : v), 2)], {
        type: "application/json",
      });
      const a = document.createElement("a");
      a.href = URL.createObjectURL(blob);
      a.download = `meditag-my-data-${new Date().toISOString().slice(0, 10)}.json`;
      a.click();
      setTimeout(() => URL.revokeObjectURL(a.href), 1000);
    } catch (e) {
      console.error(e);
      setError("Couldn't prepare your download. Check your connection and try again.");
    } finally {
      setExporting(false);
    }
  }

  async function deleteAccount() {
    if (confirmText !== "DELETE") return;
    setDeleting(true);
    setError(null);
    try {
      await callApi("/api/account/delete", { confirm: "DELETE" });
      await signOut().catch(() => {});
      router.replace("/?deleted=1");
    } catch (e) {
      setError((e as Error).message);
      setDeleting(false);
    }
  }

  return (
    <div className="mt-stagger flex flex-col gap-6">
      <PageTitle title="Settings" intro="Your data, your choice (Digital Personal Data Protection Act, 2023)." />
      {error && <Notice tone="peach">{error}</Notice>}

      <Panel title="This device">
        <p className="text-sm text-ink-muted">
          {kept
            ? "You chose to stay logged in on this device."
            : "You'll be logged out when you close the browser or after 30 minutes without activity."}{" "}
          Logging out also clears the saved copy of your records from this browser.
        </p>
        <button onClick={() => signOut().then(() => router.replace("/"))} className={`${secondaryBtn} w-full sm:w-fit`}>Log out</button>
      </Panel>

      <Panel title="Download my data" hint="Your profile, records, tags, access log and notifications, as one JSON file.">
        <button onClick={download} disabled={exporting} className={`${secondaryBtn} w-full sm:w-fit`}>
          {exporting ? "Preparing…" : "Download my data"}
        </button>
      </Panel>

      <Panel title="Delete my account" hint="Permanent. This can't be undone.">
        <ul className="list-disc pl-5 text-sm text-ink-muted">
          <li>Your emergency profile, medical records and uploaded files are deleted.</li>
          <li>All your NFC tags and QR codes stop working at once.</li>
          <li>Doctors lose any access they had. Your login is removed.</li>
          <li>The audit log keeps only a line saying the account was deleted, with no medical data.</li>
        </ul>
        <label htmlFor="confirm" className="text-sm font-semibold">Type DELETE to confirm</label>
        <input id="confirm" value={confirmText} onChange={(e) => setConfirmText(e.target.value.toUpperCase())} className={`${inputCls} sm:max-w-xs`} autoComplete="off" />
        <button onClick={deleteAccount} disabled={confirmText !== "DELETE" || deleting} className={`${dangerBtn} w-full sm:w-fit`}>
          {deleting ? "Deleting…" : "Delete my account forever"}
        </button>
      </Panel>
    </div>
  );
}
