"use client";

import { doc, getDoc, serverTimestamp, setDoc } from "firebase/firestore";
import { useRouter } from "next/navigation";
import { useEffect, useState } from "react";
import { useSession } from "@/components/auth/AuthProvider";
import { Field, inputCls, Notice, PageTitle, Panel, primaryBtn, secondaryBtn, Spinner } from "@/components/account/ui";
import { COUNCILS, type DoctorApplication } from "@/lib/doctors";
import { ACCEPTED_FILES, fileSize, uploadFile } from "@/lib/files";
import { db } from "@/lib/firebase/client";

/** Doctor application: council registration and proof. An admin approves it on /admin. */
export function DoctorRegister() {
  const { user } = useSession();
  const router = useRouter();
  const [existing, setExisting] = useState<DoctorApplication | null | undefined>(undefined);
  const [name, setName] = useState("");
  const [registrationNumber, setRegistrationNumber] = useState("");
  const [council, setCouncil] = useState(COUNCILS[0]);
  const [hospital, setHospital] = useState("");
  const [specialty, setSpecialty] = useState("");
  const [file, setFile] = useState<File | null>(null);
  const [consent, setConsent] = useState(false);
  const [status, setStatus] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (!user) return;
    getDoc(doc(db(), "doctors", user.uid))
      .then((snap) => {
        const d = snap.exists() ? (snap.data() as DoctorApplication) : null;
        setExisting(d);
        if (d) {
          setName(d.name);
          setRegistrationNumber(d.registrationNumber);
          setCouncil(d.council);
          setHospital(d.hospital);
          setSpecialty(d.specialty ?? "");
        }
      })
      .catch(() => setExisting(null));
  }, [user]);

  async function submit(e: React.FormEvent) {
    e.preventDefault();
    if (!user) return;
    const problems = [
      name.trim().length < 3 && "Enter your full name as registered.",
      !/^[A-Za-z0-9/-]{3,20}$/.test(registrationNumber.trim()) && "Enter your registration number (letters, digits, / or -).",
      hospital.trim().length < 3 && "Enter the hospital or clinic where you work.",
      !file && !existing?.licencePath && "Attach your registration certificate (PDF or photo).",
      !consent && "Confirm the details are yours and correct.",
    ].filter(Boolean) as string[];
    if (problems.length) return setError(problems.join(" "));
    setError(null);
    try {
      let licence = existing ? { licencePath: existing.licencePath, licenceName: existing.licenceName } : null;
      if (file) {
        setStatus("Uploading your certificate…");
        const ref = await uploadFile(file, "licence");
        licence = { licencePath: ref.path, licenceName: ref.name };
      }
      setStatus("Sending…");
      await setDoc(
        doc(db(), "doctors", user.uid),
        {
          name: name.trim(),
          registrationNumber: registrationNumber.trim().toUpperCase(),
          council,
          hospital: hospital.trim(),
          specialty: specialty.trim() || null,
          ...licence,
          phone: user.phoneNumber ?? null,
          status: "pending",
          submittedAt: serverTimestamp(),
        },
        { merge: true },
      );
      router.replace("/doctor");
    } catch (err) {
      console.error(err);
      setStatus(null);
      setError((err as Error).message || "Couldn't send your application. Try again.");
    }
  }

  if (existing === undefined) return <Spinner />;
  if (existing?.status === "verified" || existing?.status === "pending") {
    return (
      <div className="flex flex-col gap-4">
        <PageTitle title="Register as a doctor" back={{ href: "/doctor", label: "For doctors" }} />
        <Notice tone="sky">{existing.status === "verified" ? "You're already verified." : "Your application is already being checked."}</Notice>
      </div>
    );
  }

  const busy = status !== null;
  return (
    <div className="mt-stagger flex flex-col gap-6">
      <PageTitle
        title="Register as a doctor"
        back={{ href: "/doctor", label: "For doctors" }}
        intro="An admin checks your Medical Council registration before you can open any patient record."
      />
      <Panel>
        <form onSubmit={submit} className="flex flex-col gap-4">
          <Field label="Full name (as registered)" htmlFor="dname">
            <input id="dname" value={name} onChange={(e) => setName(e.target.value)} maxLength={60} placeholder="e.g. Ananya Rao" className={inputCls} />
          </Field>
          <div className="grid gap-4 sm:grid-cols-2">
            <Field label="Medical Council" htmlFor="council">
              <select id="council" value={council} onChange={(e) => setCouncil(e.target.value)} className={inputCls}>
                {COUNCILS.map((c) => <option key={c}>{c}</option>)}
              </select>
            </Field>
            <Field label="Registration number" htmlFor="regno">
              <input id="regno" value={registrationNumber} onChange={(e) => setRegistrationNumber(e.target.value)} maxLength={20} placeholder="e.g. KMC-123456" className={inputCls} />
            </Field>
          </div>
          <div className="grid gap-4 sm:grid-cols-2">
            <Field label="Hospital or clinic" htmlFor="hosp">
              <input id="hosp" value={hospital} onChange={(e) => setHospital(e.target.value)} maxLength={80} placeholder="e.g. Victoria Hospital, Bengaluru" className={inputCls} />
            </Field>
            <Field label="Specialty (optional)" htmlFor="spec">
              <input id="spec" value={specialty} onChange={(e) => setSpecialty(e.target.value)} maxLength={40} placeholder="e.g. Emergency medicine" className={inputCls} />
            </Field>
          </div>
          <Field label="Registration certificate" hint="PDF or photo, under 20 MB. Only MediTag admins can open it.">
            {file || existing?.licenceName ? (
              <div className="flex items-center gap-3 rounded-xl bg-bg px-3 py-2 text-sm">
                <span className="min-w-0 flex-1 truncate">{file?.name ?? existing?.licenceName}</span>
                {file && <span className="shrink-0 text-xs text-ink-muted">{fileSize(file.size)}</span>}
              </div>
            ) : null}
            <label className={`${secondaryBtn} w-full cursor-pointer sm:w-fit`}>
              {file || existing?.licenceName ? "Choose a different file" : "Attach certificate"}
              <input type="file" accept={ACCEPTED_FILES} className="sr-only" onChange={(e) => setFile(e.target.files?.[0] ?? null)} disabled={busy} />
            </label>
          </Field>
          <label className="flex items-start gap-3 text-sm">
            <input type="checkbox" checked={consent} onChange={(e) => setConsent(e.target.checked)} className="mt-0.5 size-4 shrink-0 accent-[var(--navy)]" />
            <span>These details are mine and correct. I&apos;ll open patient records only to treat them, and I understand every view is logged and the patient is told.</span>
          </label>
          {error && <Notice tone="peach">{error}</Notice>}
          <div className="flex flex-col gap-3 sm:flex-row sm:items-center">
            <button disabled={busy} className={primaryBtn}>{busy ? "Sending…" : existing ? "Send again" : "Send for verification"}</button>
            {status && <p className="text-sm text-ink-muted" aria-live="polite">{status}</p>}
          </div>
        </form>
      </Panel>
    </div>
  );
}
