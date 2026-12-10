# MediTag: test plan and demo script (11 Dec 2026)

Phone arrives 11:00, submission 16:00. Do the steps in order: each one needs the previous one.
Live site: https://meditag-lovat.vercel.app · Test numbers (code `123456`): citizen `9999900001`,
doctor `9999900002`, admin `9999900003`.

If something fails, write down the exact message on screen and which step it was.

## 0. Before 11:00, on the laptop (15 min)

1. **Make the admin** (one time). In a terminal:
   ```bash
   cd D:\MediTag\web
   npm run make-admin -- 9999900003
   ```
   It should print `+919999900003 is now an admin`.
2. **Deploy the Firestore rules** (lets a rejected doctor send the application again):
   ```bash
   cd D:\MediTag
   firebase deploy --only firestore:rules
   ```
3. **Check `PUBLIC_BASE_URL`** in Vercel → MediTag → Settings → Environment Variables. It must be
   `https://meditag-lovat.vercel.app`. (Your QR code's print page shows the link: it must start with this.)
4. **Firebase fingerprints** for the app: Firebase console → Project settings → Your apps → Android
   `com.meditag.app` → Add fingerprint. Paste the SHA-1, save, then the SHA-256 (both are in
   `docs/handoff/2-BUILT.md`).
5. Copy `app\build\app\outputs\flutter-apk\app-debug.apk` to a USB stick or Google Drive for the phone.

## 1. Citizen, on the website (laptop or iPhone) · 15 min

1. Log in with `9999900001` **without** ticking "Keep me logged in".
2. **Emergency profile:** fill in every field. Put allergies, blood group and contacts *On tag*; keep one
   condition *Cloud only*. Save.
3. **Records:** add 2–3 records (e.g. Surgery "Appendix removed" 2019, Lab report with a PDF or photo
   attached). Open the attached file: it should open in a new tab.
4. **Dashboard:** "Medical records · 3 records" shows. Create a QR code if there isn't one.

## 2. Doctor applies, admin approves · 15 min

Use a second browser (or an Incognito window) so the citizen stays logged in.

1. Open `/doctor` → log in with `9999900002` → **Apply as a doctor**. Fill in a name, council,
   a registration number like `KMC-123456`, a hospital, attach any PDF/photo, tick the box, send.
   It should say "Your application is being checked".
2. In a third window (or after logging out), log in with `9999900003` → **Admin** tab.
   The doctor is under "Doctors waiting". Click **View certificate** (opens the file), then **Approve**.
3. Back as the doctor: the page should change to the doctor dashboard within a few seconds
   (or log out and in again). The menu now shows **Patients**.

## 3. Android phone: install and program a tag (from 11:00) · 30 min

1. On the phone: Settings → turn **NFC on**. Install `app-debug.apk` (allow "Install unknown apps").
2. Open MediTag → **My tags** → log in with `9999900001`.
   If login fails with an "app not authorized" or Play Integrity message, step 0.4 wasn't saved yet.
3. **Program a new tag** → choose "Wallet card" → hold a blank **NTAG216** flat on the back of the
   phone until it says "ready" (about 2 s). Keep it still.
4. On the website dashboard (as the citizen): the tag shows as **Active**.

Possible problems and what to tell me: "This is not an NTAG216" (wrong chip type), "refused the write"
(tag locked or moved), "moved away" (held too short). Try again holding it still in the centre of the back.

## 4. Bystander scans · 15 min

1. **iPhone:** hold the tag near the top of the iPhone. A notification appears → tap it → the emergency
   page opens with the "on tag" info.
2. **Android, MediTag app:** open the app → Scan → tap the tag → **Verified** card, works in flight mode too.
3. **QR:** scan the printed or on-screen QR code with any phone camera → same page.
4. As the citizen, **Access log** lists the QR and link scans.

## 5. Doctor taps the tag · 15 min

1. On the Android phone, in the **MediTag app**: log out, log in as `9999900002` (doctor).
   The home screen shows **Doctor: open a patient** → tap the citizen's tag → the full record opens,
   including the *Cloud only* condition and the records. Add a note.
   (Alternative: Chrome on the Android phone → website → Patients → **Tap a patient's tag**.)
2. As the citizen: a notification "A doctor opened your medical record"; **Access log** shows the
   doctor's name; **Records** shows the doctor's note.
3. Try a QR code as the doctor: it must **not** give access (only the physical tag does).

## 6. Lost tag · 5 min

1. Citizen dashboard → **Revoke** the tag.
2. Tap it with the iPhone → "This tag has been deactivated". The doctor can no longer tap it for access.

## 7. Optional before submitting

- **Settings → Download my data** (gives a JSON file).
- **Delete my account** only on a throwaway number, never on the demo accounts.

## Demo script (5 minutes)

1. Problem: unconscious accident victim, doctors know nothing (show home page).
2. Citizen profile and the "On tag / Cloud only" switches, with the 888-byte meter.
3. Tap the tag with an iPhone → emergency card, Call family / 108, send location.
4. Same tag in the app in flight mode → **Verified** (digital signature).
5. Doctor taps → full history for 24 h → note added → patient's access log and notification.
6. Revoke the tag → it stops working everywhere.
