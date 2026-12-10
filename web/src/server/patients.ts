import "server-only";
import type { DecodedIdToken } from "firebase-admin/auth";
import { FieldValue, Timestamp } from "firebase-admin/firestore";
import { audit, notify } from "./activity";
import type { EmergencyProfile } from "./core/payload";
import { byDateDesc, type MedicalEntry } from "./core/records";
import { grantId, isVerifiedDoctor } from "./doctors";
import { db } from "./firebase";
import { badRequest, forbidden, notFound } from "./http";

// A verified doctor's view of a patient, during the 24 hours after tapping their tag. Served by the API
// (not read straight from Firestore) so the website and the Android app share one access check, and every
// view is logged for the patient's access log.

function requireDoctor(user: DecodedIdToken) {
  if (!isVerifiedDoctor(user)) throw forbidden("Only verified doctors can open patient records.");
}

async function activeGrant(doctorUid: string, patientUid: string) {
  const grant = (await db().collection("accessGrants").doc(grantId(doctorUid, patientUid)).get()).data();
  const expiresAt = grant ? (grant.expiresAt as Timestamp).toMillis() : 0;
  if (expiresAt <= Date.now()) throw forbidden("Your 24-hour access has ended. Tap the patient's tag again.");
  return { expiresAt, tagId: grant!.tagId as string };
}

const iso = (t: unknown) => (t instanceof Timestamp ? t.toDate().toISOString() : null);

/** Doctor: patients whose tag they tapped in the last 24 hours. */
export async function listMyPatients(user: DecodedIdToken) {
  requireDoctor(user);
  const grants = await db().collection("accessGrants").where("doctorUid", "==", user.uid).get();
  const now = Date.now();
  const active = grants.docs.map((d) => d.data()).filter((g) => (g.expiresAt as Timestamp).toMillis() > now);
  const patients = await Promise.all(
    active.map(async (g) => {
      const profile = (await db().collection("emergencyProfiles").doc(g.patientUid).get()).data() as EmergencyProfile | undefined;
      return {
        patientUid: g.patientUid as string,
        name: profile?.name ?? "Unknown patient",
        bloodGroup: profile?.bloodGroup ?? null,
        grantedAt: iso(g.grantedAt),
        expiresAt: (g.expiresAt as Timestamp).toMillis(),
      };
    }),
  );
  return { patients: patients.sort((a, b) => b.expiresAt - a.expiresAt) };
}

/** Doctor: full emergency profile and medical history of one patient. */
export async function patientRecord(user: DecodedIdToken, patientUid: string) {
  requireDoctor(user);
  const { expiresAt } = await activeGrant(user.uid, patientUid);
  const [profileSnap, entriesSnap] = await Promise.all([
    db().collection("emergencyProfiles").doc(patientUid).get(),
    db().collection("medicalRecords").doc(patientUid).collection("entries").get(),
  ]);
  if (!profileSnap.exists) throw notFound("This patient has no profile.");
  const entries = entriesSnap.docs
    .map((d) => {
      const e = d.data() as MedicalEntry & { createdAt?: Timestamp };
      return { ...e, id: d.id, createdAt: iso(e.createdAt) };
    })
    .sort(byDateDesc);
  await audit({ actorUid: user.uid, action: "record.viewed", targetUid: patientUid });
  return { patientUid, profile: profileSnap.data() as EmergencyProfile, entries, expiresAt };
}

/** Doctor: add a clinical note to the patient's history (only while access is active). The patient is told. */
export async function addDoctorNote(user: DecodedIdToken, patientUid: string, title: string, text: string) {
  requireDoctor(user);
  await activeGrant(user.uid, patientUid);
  if (!title.trim() || title.length > 80) throw badRequest("Add a short title (under 80 characters).");
  if (!text.trim() || text.length > 2000) throw badRequest("Write the note (under 2000 characters).");
  const doctor = (await db().collection("doctors").doc(user.uid).get()).data();
  const authorName = `Dr ${doctor?.name ?? "(verified doctor)"}`;
  const ref = await db()
    .collection("medicalRecords")
    .doc(patientUid)
    .collection("entries")
    .add({
      type: "note",
      title: title.trim(),
      notes: text.trim(),
      date: new Date().toISOString().slice(0, 10),
      hospital: doctor?.hospital ?? null,
      authorType: "doctor",
      authorId: user.uid,
      authorName,
      createdAt: FieldValue.serverTimestamp(),
    });
  await audit({ actorUid: user.uid, action: "note.added", targetUid: patientUid, extra: { entryId: ref.id } });
  await notify(patientUid, { kind: "note-added", title: "A doctor added a note to your record", body: `${authorName}: ${title.trim()}` });
  return { id: ref.id };
}
