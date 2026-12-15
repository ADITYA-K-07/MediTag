// Load test: N citizens sign in at the same time and use the live system, then their accounts are deleted.
//
//   cd web
//   npm run load-test                 # 50 users against PUBLIC_BASE_URL
//   npm run load-test -- --users 10   # fewer users
//   npm run load-test -- --keep       # keep the accounts afterwards, to look at them in the Firebase console
//   npm run load-test -- --cleanup    # only remove leftover load-test accounts
//
// Phone OTP can't be automated (reCAPTCHA + real SMS), so each account is created with the Firebase Admin SDK
// and signs in with a custom token. Everything after that is the real path a citizen takes:
//   1. sign in (Firebase Auth REST)            -> ID token
//   2. create users/{uid}                      (Firestore REST with the user's token, so security rules apply)
//   3. save emergencyProfiles/{uid}            (rules)
//   4. add a medical record entry              (rules)
//   5. read the profile back                   (rules)
//   6. POST /api/tags/qr                       (live server: token check, Admin SDK writes)
//   7. GET  /e/<tagId>?via=qr                  (public emergency page, logs a scan)
//   8. a stranger's token can't read the profile (rules must refuse)
//   9. POST /api/account/delete                (live server deletes everything, including the login)
// Writes a Markdown report to docs/testing/.
import { cert, initializeApp } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";
import { getFirestore } from "firebase-admin/firestore";
import { mkdirSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { makePerson } from "./load-test-people.mjs";

const args = process.argv.slice(2);
const flag = (name) => args.includes(`--${name}`);
const option = (name, fallback) => {
  const i = args.indexOf(`--${name}`);
  return i >= 0 && args[i + 1] ? args[i + 1] : fallback;
};
const USERS = Math.max(1, Math.min(200, Number(option("users", "50"))));
// The live site by default (.env.local's PUBLIC_BASE_URL is usually localhost); --base http://localhost:3000 for a dev server.
const BASE = option("base", "https://meditag-lovat.vercel.app").replace(/\/$/, "");
const PREFIX = "loadtest-";
const KEEP = flag("keep");

const need = (name) => {
  const v = process.env[name];
  if (!v) {
    console.error(`${name} is not set. Run this from web/ with .env.local in place (npm run load-test).`);
    process.exit(1);
  }
  return v;
};
const rawAccount = need("FIREBASE_SERVICE_ACCOUNT");
const API_KEY = need("NEXT_PUBLIC_FIREBASE_API_KEY");
const PROJECT = need("NEXT_PUBLIC_FIREBASE_PROJECT_ID");
const account = JSON.parse(rawAccount.trimStart().startsWith("{") ? rawAccount : Buffer.from(rawAccount, "base64").toString("utf8"));
initializeApp({ credential: cert(account) });
const adminAuth = getAuth();
const adminDb = getFirestore();

const uidOf = (i) => `${PREFIX}${String(i).padStart(3, "0")}`;
const DOCS = `https://firestore.googleapis.com/v1/projects/${PROJECT}/databases/(default)/documents`;

// ---- Firestore REST encoding ----
function value(v) {
  if (v === null || v === undefined) return { nullValue: null };
  if (typeof v === "boolean") return { booleanValue: v };
  if (typeof v === "number") return Number.isInteger(v) ? { integerValue: String(v) } : { doubleValue: v };
  if (typeof v === "string") return { stringValue: v };
  if (v instanceof Date) return { timestampValue: v.toISOString() };
  if (Array.isArray(v)) return { arrayValue: { values: v.map(value) } };
  return { mapValue: { fields: fields(v) } };
}
const fields = (obj) => Object.fromEntries(Object.entries(obj).map(([k, v]) => [k, value(v)]));

// ---- HTTP with timing ----
async function call(url, { method = "GET", token, body, headers = {} } = {}) {
  const started = performance.now();
  const res = await fetch(url, {
    method,
    headers: {
      ...(body ? { "content-type": "application/json" } : {}),
      ...(token ? { authorization: `Bearer ${token}` } : {}),
      // The web API key may be limited to the site's own pages.
      referer: `${BASE}/`,
      ...headers,
    },
    body: body ? JSON.stringify(body) : undefined,
  });
  const text = await res.text();
  let json = null;
  try {
    json = JSON.parse(text);
  } catch {
    /* HTML or empty */
  }
  return { status: res.status, ok: res.ok, json, text, ms: performance.now() - started };
}

const short = (r) => `HTTP ${r.status} ${(r.json?.error?.message ?? r.json?.error ?? r.text ?? "").toString().slice(0, 140)}`;

// ---- one citizen ----
async function runUser(i, results) {
  const uid = uidOf(i);
  const person = makePerson(i);
  const name = person.name;
  const steps = [];
  results.push({ uid, name, city: person.city, steps });
  const step = async (label, fn) => {
    const started = performance.now();
    try {
      const detail = await fn();
      steps.push({ label, ok: true, ms: performance.now() - started, detail });
      return detail;
    } catch (e) {
      steps.push({ label, ok: false, ms: performance.now() - started, detail: e.message });
      throw e;
    }
  };
  let token;
  try {
    await step("Account created (Admin SDK)", async () => {
      await adminAuth.createUser({ uid, displayName: name });
    });
    token = await step("Sign in (Firebase Auth)", async () => {
      const customToken = await adminAuth.createCustomToken(uid);
      const r = await call(`https://identitytoolkit.googleapis.com/v1/accounts:signInWithCustomToken?key=${API_KEY}`, {
        method: "POST",
        body: { token: customToken, returnSecureToken: true },
      });
      if (!r.ok || !r.json?.idToken) throw new Error(short(r));
      return r.json.idToken;
    });
    await step("Create users doc (rules)", async () => {
      const r = await call(`${DOCS}/users?documentId=${uid}`, {
        method: "POST",
        token,
        body: { fields: fields({ role: "citizen", phone: null, email: null, createdAt: new Date(), loadTest: true }) },
      });
      if (!r.ok) throw new Error(short(r));
    });
    await step("Save emergency profile (rules)", async () => {
      const profile = { ...person.profile, updatedAt: new Date(), loadTest: true };
      const r = await call(`${DOCS}/emergencyProfiles/${uid}`, { method: "PATCH", token, body: { fields: fields(profile) } });
      if (!r.ok) throw new Error(short(r));
    });
    await step("Add medical records (rules)", async () => {
      for (const rec of person.records) {
        const entry = { ...rec, fileRefs: [], authorType: "citizen", authorId: uid, createdAt: new Date() };
        const r = await call(`${DOCS}/medicalRecords/${uid}/entries`, { method: "POST", token, body: { fields: fields(entry) } });
        if (!r.ok) throw new Error(short(r));
      }
      return person.records.length;
    });
    await step("Read profile back (rules)", async () => {
      const r = await call(`${DOCS}/emergencyProfiles/${uid}`, { token });
      if (!r.ok) throw new Error(short(r));
      if (r.json?.fields?.name?.stringValue !== name) throw new Error("profile read back did not match");
    });
    const tagId = await step("Create QR code (API)", async () => {
      const r = await call(`${BASE}/api/tags/qr`, { method: "POST", token, body: { label: "Wallet QR" } });
      if (!r.ok || !r.json?.tagId) throw new Error(short(r));
      return r.json.tagId;
    });
    await step("Open emergency page (public)", async () => {
      const r = await call(`${BASE}/e/${tagId}?via=qr`);
      if (!r.ok) throw new Error(short(r));
      const shown = [name, name.replaceAll("'", "&#x27;"), name.replaceAll("'", "&#39;")].some((n) => r.text.includes(n));
      if (!shown) throw new Error("page loaded but did not show the citizen's name");
    });
  } catch {
    // The failed step is recorded; cleanup still runs below.
  }
  return { uid, token };
}

// A different citizen's token must not read this profile (security rules check).
async function strangerCheck(a, b, results) {
  const r = await call(`${DOCS}/emergencyProfiles/${b.uid}`, { token: a.token });
  const entry = results.find((x) => x.uid === a.uid);
  entry.steps.push({ label: "Stranger can't read another profile (rules)", ok: r.status === 403, ms: r.ms, detail: `HTTP ${r.status}` });
}

async function deleteViaApi(user, results) {
  const entry = results.find((x) => x.uid === user.uid);
  if (!user.token) return false;
  try {
    const r = await call(`${BASE}/api/account/delete`, { method: "POST", token: user.token, body: { confirm: "DELETE" } });
    entry.steps.push({ label: "Delete account (API)", ok: r.ok, ms: r.ms, detail: r.ok ? "" : short(r) });
    return r.ok;
  } catch (e) {
    entry.steps.push({ label: "Delete account (API)", ok: false, ms: 0, detail: e.message });
    return false;
  }
}

// Removes whatever a failed run left behind, using the Admin SDK.
async function sweep() {
  const removed = [];
  const list = await adminAuth.listUsers(1000);
  for (const u of list.users.filter((x) => x.uid.startsWith(PREFIX))) {
    const uid = u.uid;
    const refs = [
      ...(await adminDb.collection("medicalRecords").doc(uid).collection("entries").listDocuments()),
      ...(await adminDb.collection("tags").where("ownerUid", "==", uid).get()).docs.flatMap((d) => [d.ref, adminDb.collection("tagSecrets").doc(d.id)]),
      ...(await adminDb.collection("publicScans").where("ownerUid", "==", uid).get()).docs.map((d) => d.ref),
      ...(await adminDb.collection("users").doc(uid).collection("notifications").listDocuments()),
      adminDb.collection("medicalRecords").doc(uid),
      adminDb.collection("emergencyProfiles").doc(uid),
      adminDb.collection("users").doc(uid),
    ];
    const batch = adminDb.batch();
    refs.forEach((ref) => batch.delete(ref));
    await batch.commit();
    await adminAuth.deleteUser(uid);
    removed.push(uid);
  }
  return removed;
}

// ---- report ----
const pct = (sorted, p) => (sorted.length ? sorted[Math.min(sorted.length - 1, Math.ceil((p / 100) * sorted.length) - 1)] : 0);
const fmt = (ms) => `${Math.round(ms)} ms`;

function report(results, meta) {
  const labels = [...new Set(results.flatMap((r) => r.steps.map((s) => s.label)))];
  const rows = labels.map((label) => {
    const all = results.flatMap((r) => r.steps.filter((s) => s.label === label));
    const ok = all.filter((s) => s.ok);
    const times = ok.map((s) => s.ms).sort((a, b) => a - b);
    return { label, passed: ok.length, total: all.length, p50: pct(times, 50), p95: pct(times, 95), max: times.at(-1) ?? 0 };
  });
  const fullyPassed = results.filter((r) => r.steps.length && r.steps.every((s) => s.ok)).length;
  const failures = results.flatMap((r) => r.steps.filter((s) => !s.ok).map((s) => `- ${r.uid} - ${s.label}: ${s.detail}`));
  return [
    `# Load test: ${meta.users} citizens at once`,
    "",
    `- **Run:** ${meta.startedAt} (${meta.durationS} s in total)`,
    `- **Target:** ${BASE} (Firebase project \`${PROJECT}\`)`,
    `- **Result:** ${fullyPassed} of ${meta.users} users passed every step`,
    `- **Peak:** ${meta.users} users signed in and active at the same time; ${meta.liveProfiles} load-test profiles existed in Firestore at the peak`,
    KEEP
      ? `- **Accounts kept:** ${meta.leftAfter} accounts left in place to inspect; remove them with \`npm run load-test -- --cleanup\``
      : `- **Cleanup:** ${meta.leftAfter} load-test accounts left afterwards${meta.swept.length ? ` (${meta.swept.length} removed by the Admin SDK sweep)` : ""}`,
    "",
    "Phone OTP can't be automated (reCAPTCHA and real SMS), so each account was created with the Firebase Admin SDK and signed in",
    "with a custom token. Every later step is the same path a real citizen takes, with Firestore security rules and the live API.",
    "",
    "The citizens are fictional: realistic Indian names, ages, blood groups, conditions, medicines, contacts and records, generated",
    "by `load-test-people.mjs` (the same 50 every run). Their account ids start with `loadtest-` and their documents carry `loadTest: true`.",
    "",
    "| Step | Passed | Median | 95th percentile | Slowest |",
    "| --- | --- | --- | --- | --- |",
    ...rows.map((r) => `| ${r.label} | ${r.passed} / ${r.total} | ${fmt(r.p50)} | ${fmt(r.p95)} | ${fmt(r.max)} |`),
    "",
    failures.length ? "## Failures\n\n" + failures.join("\n") : "No failures.",
    "",
  ].join("\n");
}

// ---- main ----
if (flag("cleanup")) {
  const removed = await sweep();
  console.log(removed.length ? `Removed ${removed.length} leftover load-test accounts.` : "No load-test accounts found.");
  process.exit(0);
}

const leftovers = (await adminAuth.listUsers(1000)).users.filter((u) => u.uid.startsWith(PREFIX));
if (leftovers.length) {
  console.error(`${leftovers.length} load-test accounts from an earlier run still exist. Run: npm run load-test -- --cleanup`);
  process.exit(1);
}

const startedAt = new Date();
console.log(`Load test: ${USERS} citizens at once against ${BASE} ...`);
const results = [];
const t0 = performance.now();
const users = await Promise.all(Array.from({ length: USERS }, (_, k) => runUser(k + 1, results)));
results.sort((a, b) => a.uid.localeCompare(b.uid));

const liveProfiles = (await adminDb.collection("emergencyProfiles").where("loadTest", "==", true).count().get()).data().count;
const signedIn = users.filter((u) => u.token);
await Promise.all(signedIn.map((u, k) => (signedIn.length > 1 ? strangerCheck(u, signedIn[(k + 1) % signedIn.length], results) : null)));

let swept = [];
if (!KEEP) {
  console.log("Deleting the test accounts through the API ...");
  await Promise.all(users.map((u) => deleteViaApi(u, results)));
  swept = await sweep();
}
const leftAfter = (await adminAuth.listUsers(1000)).users.filter((u) => u.uid.startsWith(PREFIX)).length;

const meta = {
  users: USERS,
  startedAt: startedAt.toISOString().replace("T", " ").slice(0, 19) + " UTC",
  durationS: ((performance.now() - t0) / 1000).toFixed(1),
  liveProfiles,
  swept,
  leftAfter,
};
const md = report(results, meta);
const out = join(dirname(fileURLToPath(import.meta.url)), "..", "..", "docs", "testing", `load-test-${USERS}-users.md`);
mkdirSync(dirname(out), { recursive: true });
writeFileSync(out, md);
console.log("\n" + md);
console.log(`Report saved to ${out}`);
