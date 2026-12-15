# Load test: 50 citizens at once

- **Run:** 2026-12-15 06:17:21 UTC (12.0 s in total)
- **Target:** https://meditag-lovat.vercel.app (Firebase project `meditag-598f1`)
- **Result:** 50 of 50 users passed every step
- **Peak:** 50 users signed in and active at the same time; 50 load-test profiles existed in Firestore at the peak
- **Accounts kept:** 50 accounts left in place to inspect; remove them with `npm run load-test -- --cleanup`

Phone OTP can't be automated (reCAPTCHA and real SMS), so each account was created with the Firebase Admin SDK and signed in
with a custom token. Every later step is the same path a real citizen takes, with Firestore security rules and the live API.

The citizens are fictional: realistic Indian names, ages, blood groups, conditions, medicines, contacts and records, generated
by `load-test-people.mjs` (the same 50 every run). Their account ids start with `loadtest-` and their documents carry `loadTest: true`.

| Step | Passed | Median | 95th percentile | Slowest |
| --- | --- | --- | --- | --- |
| Account created (Admin SDK) | 50 / 50 | 1257 ms | 1733 ms | 2176 ms |
| Sign in (Firebase Auth) | 50 / 50 | 427 ms | 515 ms | 542 ms |
| Create users doc (rules) | 50 / 50 | 153 ms | 236 ms | 326 ms |
| Save emergency profile (rules) | 50 / 50 | 160 ms | 205 ms | 218 ms |
| Add medical records (rules) | 50 / 50 | 311 ms | 553 ms | 586 ms |
| Read profile back (rules) | 50 / 50 | 66 ms | 111 ms | 130 ms |
| Create QR code (API) | 50 / 50 | 4905 ms | 6082 ms | 6128 ms |
| Open emergency page (public) | 50 / 50 | 1908 ms | 4843 ms | 5365 ms |
| Stranger can't read another profile (rules) | 50 / 50 | 201 ms | 202 ms | 203 ms |

No failures.
## What this shows

- **50 citizens signed in and used the system at the same time with no errors**, on the free plans (Firebase Spark, Vercel Hobby, Supabase free).
- **Each citizen did what a real user does:** signed in, saved an emergency profile, added 1–5 medical records, created a QR code, and had their public emergency page opened.
- **Security rules held under load:** in all 50 cases, another user's login was refused when it tried to read someone else's profile (HTTP 403).
- **Database operations stayed fast:** about 0.1–0.6 s each with 50 users at once.
- **The live server handled every request.** The QR call took about 5–6 s. Most of that is Vercel's free plan starting server instances ("cold start"); a 2-user run took just as long.
- **The 50 accounts were kept**, so they can be inspected in the Firebase console (Authentication and Firestore). They are listed in `load-test-50-citizens.md`.

The citizens are fictional test data, not real people. Phone OTP can't be automated, so they have no phone number on their login.

## How to repeat it

```bash
cd web
npm run load-test                  # 50 users, deleted again at the end (tests account deletion too)
npm run load-test -- --keep        # 50 users, kept for inspection
npm run load-test -- --cleanup     # remove kept or leftover test accounts
```
