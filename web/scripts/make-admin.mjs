// One-off: make a MediTag admin. Run from web/ with your .env.local in place:
//   npm run make-admin -- 9999900003
// Finds (or creates) the Firebase user with that Indian mobile number and gives them the admin role.
// They must log out and back in (or wait up to an hour) for the website to see the new role.
import { cert, initializeApp } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";
import { FieldValue, getFirestore } from "firebase-admin/firestore";

const digits = (process.argv[2] ?? "").replace(/\D/g, "").replace(/^91(?=\d{10}$)/, "");
if (!/^[6-9]\d{9}$/.test(digits)) {
  console.error("Usage: npm run make-admin -- <10-digit mobile number>, e.g. 9999900003");
  process.exit(1);
}
const phoneNumber = `+91${digits}`;

const raw = process.env.FIREBASE_SERVICE_ACCOUNT;
if (!raw) {
  console.error("FIREBASE_SERVICE_ACCOUNT is not set. Run this from web/ with .env.local filled in (see SETUP.md).");
  process.exit(1);
}
const json = raw.trimStart().startsWith("{") ? raw : Buffer.from(raw, "base64").toString("utf8");
initializeApp({ credential: cert(JSON.parse(json)) });

const auth = getAuth();
let user;
try {
  user = await auth.getUserByPhoneNumber(phoneNumber);
} catch (e) {
  if (e?.code !== "auth/user-not-found") throw e;
  user = await auth.createUser({ phoneNumber });
  console.log(`Created a new account for ${phoneNumber}.`);
}
await auth.setCustomUserClaims(user.uid, { role: "admin" });
await getFirestore()
  .collection("users")
  .doc(user.uid)
  .set({ role: "admin", phone: phoneNumber, updatedAt: FieldValue.serverTimestamp() }, { merge: true });
await getFirestore().collection("auditLogs").add({ actorUid: "script:make-admin", action: "admin.granted", targetUid: user.uid, timestamp: FieldValue.serverTimestamp() });
console.log(`${phoneNumber} is now an admin (uid ${user.uid}). Log in at /login, then open /admin.`);
