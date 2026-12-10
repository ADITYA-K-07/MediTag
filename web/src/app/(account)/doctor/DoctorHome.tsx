"use client";

import { doc, onSnapshot } from "firebase/firestore";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { useCallback, useEffect, useRef, useState } from "react";
import { useSession } from "@/components/auth/AuthProvider";
import { Icon } from "@/components/Icon";
import { fmtDateTime, Notice, PageTitle, Panel, primaryBtn, secondaryBtn, Spinner } from "@/components/account/ui";
import { ApiCallError, callApi } from "@/lib/apiClient";
import { ACCESS_DENIALS, tagIdFromUrl, type DoctorApplication } from "@/lib/doctors";
import { auth, db } from "@/lib/firebase/client";
import { readOneTag, webNfcSupported } from "@/lib/tag/web-nfc";

interface PatientRow {
  patientUid: string;
  name: string;
  bloodGroup: string | null;
  expiresAt: number;
}

/** /doctor: apply, see the application's status, or (once verified) tap a tag and open patients. */
export function DoctorHome() {
  const { user, role, verified } = useSession();
  const [application, setApplication] = useState<DoctorApplication | null | undefined>(undefined);

  useEffect(() => {
    if (!user) return;
    return onSnapshot(
      doc(db(), "doctors", user.uid),
      (snap) => setApplication(snap.exists() ? (snap.data() as DoctorApplication) : null),
      () => setApplication(null),
    );
  }, [user]);

  // Approved while logged in: refresh the login token so the new doctor role applies without logging out.
  useEffect(() => {
    if (application?.status === "verified" && !(role === "doctor" && verified)) auth().currentUser?.getIdToken(true);
  }, [application?.status, role, verified]);

  if (role === "doctor" && verified) return <Dashboard name={application?.name} />;
  if (application === undefined) return <Spinner />;

  return (
    <div className="mt-stagger flex flex-col gap-6">
      <PageTitle
        title="For doctors"
        intro="Verified doctors can open a patient's full medical history for 24 hours, but only after physically tapping the patient's MediTag. Every view is logged and the patient is told."
      />
      {application === null && (
        <Panel title="Get verified">
          <ol className="flex list-decimal flex-col gap-1 pl-5 text-sm text-ink-muted">
            <li>Send your Medical Council registration number and a photo or PDF of your registration certificate.</li>
            <li>A MediTag admin checks it, usually within a day.</li>
            <li>Then tap a patient&apos;s tag with the MediTag app, or with Chrome on Android, to open their record.</li>
          </ol>
          <Link href="/doctor/register" className={`${primaryBtn} w-full sm:w-fit`}>Apply as a doctor</Link>
        </Panel>
      )}
      {application?.status === "pending" && (
        <Notice tone="sky" title="Your application is being checked">
          We&apos;ve got your details ({application.council}, reg. no. {application.registrationNumber}). You&apos;ll get a notification here when an admin approves it.
        </Notice>
      )}
      {application?.status === "verified" && <Notice tone="mint" title="You're verified">Setting up your doctor access…</Notice>}
      {application?.status === "rejected" && (
        <>
          <Notice tone="peach" title="Your application wasn't approved">Reason: {application.rejectionReason || "not given"}</Notice>
          <Link href="/doctor/register" className={`${secondaryBtn} w-full sm:w-fit`}>Fix and send again</Link>
        </>
      )}
    </div>
  );
}

function Dashboard({ name }: { name?: string }) {
  const router = useRouter();
  const [patients, setPatients] = useState<PatientRow[] | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [tapping, setTapping] = useState(false);
  const abort = useRef<AbortController | null>(null);
  const [nfc] = useState(() => (typeof window === "undefined" ? false : webNfcSupported()));

  const load = useCallback(async () => {
    try {
      setPatients((await callApi<{ patients: PatientRow[] }>("/api/doctor/patients")).patients);
    } catch (e) {
      setError((e as Error).message);
      setPatients([]);
    }
  }, []);

  useEffect(() => {
    // eslint-disable-next-line react-hooks/set-state-in-effect -- loads the list once the page opens
    load();
    return () => abort.current?.abort();
  }, [load]);

  async function tap() {
    setError(null);
    setTapping(true);
    abort.current = new AbortController();
    try {
      const read = await readOneTag(abort.current.signal);
      const tagId = tagIdFromUrl(read.url);
      if (!tagId) throw new Error("That isn't a MediTag. Hold the patient's MediTag to the back of your phone.");
      const { patientUid } = await callApi<{ patientUid: string }>("/api/access", { tagId, nfcUid: read.serialNumber, tappedAt: Date.now() });
      router.push(`/doctor/patients/${patientUid}`);
    } catch (e) {
      if ((e as Error).name === "AbortError") return;
      const reason = e instanceof ApiCallError ? String(e.details.reason ?? "") : "";
      setError(ACCESS_DENIALS[reason] ?? (e as Error).message);
    } finally {
      setTapping(false);
    }
  }

  return (
    <div className="mt-stagger flex flex-col gap-6">
      <PageTitle title={name ? `Dr ${name}` : "Your patients"} intro="Tap a patient's MediTag to open their full history for 24 hours." />

      <Panel title="Open a patient's record">
        {nfc ? (
          tapping ? (
            <div className="flex flex-col items-center gap-3 py-4 text-center">
              <span className="relative flex size-20 items-center justify-center rounded-full bg-sky-pastel text-sky">
                <span className="mt-pulse absolute inset-0 rounded-full bg-sky-pastel" />
                <Icon name="nfc" size={34} />
              </span>
              <p className="font-bold">Hold the patient&apos;s tag to the back of your phone</p>
              <button onClick={() => abort.current?.abort()} className={secondaryBtn}>Cancel</button>
            </div>
          ) : (
            <button onClick={tap} className={`${primaryBtn} w-full sm:w-fit`}>
              <Icon name="nfc" size={20} /> Tap a patient&apos;s tag
            </button>
          )
        ) : (
          <Notice tone="sky">
            Tapping tags works in the <b>MediTag Android app</b> (Doctor: open a patient), or on this website in <b>Chrome on Android</b>. Patients you open there appear below.
          </Notice>
        )}
        {error && <Notice tone="peach">{error}</Notice>}
      </Panel>

      <Panel title="Recent patients" hint="Access ends 24 hours after your tap." action={<button onClick={load} className="text-sm font-semibold text-lavender">Refresh</button>}>
        {patients === null ? (
          <Spinner />
        ) : patients.length === 0 ? (
          <p className="text-sm text-ink-muted">No patients in the last 24 hours.</p>
        ) : (
          <ul className="flex flex-col">
            {patients.map((p) => (
              <li key={p.patientUid}>
                <Link href={`/doctor/patients/${p.patientUid}`} className="flex items-center gap-3 border-b border-line py-3 last:border-0 hover:bg-bg/60">
                  <span className="flex size-10 shrink-0 items-center justify-center rounded-xl bg-periwinkle-pastel font-bold text-[#3B4FA8]">
                    {p.name.split(" ").map((w) => w[0]).slice(0, 2).join("")}
                  </span>
                  <div className="min-w-0 flex-1">
                    <p className="truncate font-semibold">{p.name}</p>
                    <p className="text-[12.5px] text-ink-muted">Access until {fmtDateTime(new Date(p.expiresAt))}</p>
                  </div>
                  {p.bloodGroup && <span className="shrink-0 rounded-full bg-rose-pastel px-2.5 py-1 text-xs font-bold text-rose">{p.bloodGroup}</span>}
                  <Icon name="chevron" size={18} className="shrink-0 text-ink-muted" />
                </Link>
              </li>
            ))}
          </ul>
        )}
      </Panel>
    </div>
  );
}
