import "server-only";
import { audit } from "./activity";
import { deleteUserFiles } from "./files";
import { adminAuth, db } from "./firebase";

/**
 * DPDP "right to erasure": removes the user's profile, medical history, files, tags (so every tag and QR
 * code stops working), notifications, doctor application and login. The audit log keeps a record that the
 * account was deleted (who and when), with no medical data in it.
 */
export async function deleteAccount(uid: string) {
  const store = db();
  const batchDelete = async (refs: FirebaseFirestore.DocumentReference[]) => {
    for (let i = 0; i < refs.length; i += 400) {
      const batch = store.batch();
      refs.slice(i, i + 400).forEach((r) => batch.delete(r));
      await batch.commit();
    }
  };

  const [entries, notifications, tags, grantsAsPatient, grantsAsDoctor, scans] = await Promise.all([
    store.collection("medicalRecords").doc(uid).collection("entries").listDocuments(),
    store.collection("users").doc(uid).collection("notifications").listDocuments(),
    store.collection("tags").where("ownerUid", "==", uid).get(),
    store.collection("accessGrants").where("patientUid", "==", uid).get(),
    store.collection("accessGrants").where("doctorUid", "==", uid).get(),
    store.collection("publicScans").where("ownerUid", "==", uid).get(),
  ]);

  await deleteUserFiles(uid);
  await batchDelete([
    ...entries,
    ...notifications,
    ...tags.docs.map((d) => d.ref),
    ...tags.docs.map((d) => store.collection("tagSecrets").doc(d.id)),
    ...grantsAsPatient.docs.map((d) => d.ref),
    ...grantsAsDoctor.docs.map((d) => d.ref),
    ...scans.docs.map((d) => d.ref),
    store.collection("medicalRecords").doc(uid),
    store.collection("emergencyProfiles").doc(uid),
    store.collection("doctors").doc(uid),
    store.collection("users").doc(uid),
  ]);
  await audit({ actorUid: uid, action: "account.deleted", targetUid: uid });
  await adminAuth().deleteUser(uid);
  return { ok: true };
}
