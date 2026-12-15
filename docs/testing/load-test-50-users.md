# Load test: 50 citizens at once

- **Run:** 2026-12-15 04:21:07 UTC (22.9 s in total)
- **Target:** https://meditag-lovat.vercel.app (Firebase project `meditag-598f1`)
- **Result:** 50 of 50 users passed every step
- **Peak:** 50 users signed in and active at the same time; 50 load-test profiles existed in Firestore at the peak
- **Cleanup:** 0 load-test accounts left afterwards

Phone OTP can't be automated (reCAPTCHA and real SMS), so each account was created with the Firebase Admin SDK and signed in
with a custom token. Every later step is the same path a real citizen takes, with Firestore security rules and the live API.

| Step | Passed | Median | 95th percentile | Slowest |
| --- | --- | --- | --- | --- |
| Account created (Admin SDK) | 50 / 50 | 1883 ms | 2263 ms | 2422 ms |
| Sign in (Firebase Auth) | 50 / 50 | 1230 ms | 1533 ms | 1580 ms |
| Create users doc (rules) | 50 / 50 | 414 ms | 561 ms | 569 ms |
| Save emergency profile (rules) | 50 / 50 | 431 ms | 547 ms | 580 ms |
| Add medical record (rules) | 50 / 50 | 467 ms | 582 ms | 601 ms |
| Read profile back (rules) | 50 / 50 | 456 ms | 524 ms | 552 ms |
| Create QR code (API) | 50 / 50 | 5976 ms | 6608 ms | 6711 ms |
| Open emergency page (public) | 50 / 50 | 1478 ms | 5488 ms | 5595 ms |
| Stranger can't read another profile (rules) | 50 / 50 | 217 ms | 219 ms | 223 ms |
| Delete account (API) | 50 / 50 | 3151 ms | 4553 ms | 4568 ms |

No failures.
## What this shows

- **50 citizens signed in and used the system at the same time with no errors**, on the free plans (Firebase Spark, Vercel Hobby, Supabase free).
- **Security rules held under load:** in all 50 cases, a different user's login was refused when it tried to read someone else's profile (HTTP 403).
- **Database operations stayed fast:** creating, saving, adding a record and reading back took about 0.4–0.6 s each with 50 users at once.
- **The live server handled every request.** The QR and delete calls took 3–7 s. Most of that is Vercel's free plan starting server instances ("cold start") as 50 requests arrive together. The 2-user trial run showed similar times, so the delay is not caused by the number of users.
- **Account deletion worked for all 50:** each account's login, profile, records, QR code and scans were removed. Only the audit entry "account deleted" (who and when, no medical data) is kept, by design.

## How to repeat it

```bash
cd web
npm run load-test                  # 50 users against the live site
npm run load-test -- --users 100   # a bigger run
npm run load-test -- --cleanup     # remove leftovers if a run is interrupted
```

The script needs `web/.env.local` (the Firebase service account and the web API key). It refuses to start if accounts from an earlier run are still there.
