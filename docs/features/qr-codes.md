# MediTag: QR code support

> Status: **built on branch `feature/qr-codes`** (website only). Checked in the browser preview, except the
> signed-in pages (login hits reCAPTCHA there) and real printing/scanning, which the user tests.
> Read with `docs/handoff/1-GOAL.md`, `2-BUILT.md` and `3-NEXT.md`.

## Why

Many phones can't read NFC tags (no NFC chip, NFC switched off, or the bystander doesn't know how to tap),
but almost every phone camera reads QR codes. A QR code gives those phones a way into the same
emergency page that an NFC tag opens.

## The idea in one line

A MediTag QR code holds **only the link** `https://<site>/e/<tagId>`, the same link already written on every
NFC tag. It never holds medical data.

Why only the link:
- A QR code can be photographed from across a room, unlike an NFC tag, which has to be touched. A bare link
  reveals nothing by itself.
- The page always shows the **latest** profile, so printed cards never go out of date.
- **Revoking** the code stops it working at once.

## Limits

| Kind | Active at once | Made from | Needs the app? |
|---|---|---|---|
| NFC tag (NTAG216) | **3** | Android app | yes (to write and lock the tag) |
| QR-only code | **1** | website (any phone or computer, including iPhone) | no |

- **"Print QR" for an NFC tag** reuses that tag's own link, so it **doesn't** use up the one QR-only slot.
  This is how the QR gets printed on the NFC wallet card itself; revoking the lost card kills both.
- Revoking a code frees its slot, so a new one can be made.
- Pending NFC tags (prepared but not confirmed) don't count, as today.

## What the user sees

**Citizen dashboard (`/citizen`), tag list**
- Each active NFC tag gets a **QR** button, which opens the print page for that tag.
- A **Create QR code** button appears when there is no active QR-only code. It is disabled until the
  emergency profile is filled in, with the same message the app shows.
- A QR-only code shows in the list with a **QR** badge, and has **Print** and **Revoke** like the others.

**Print page (`/citizen/tags/[tagId]/print`)**, signed-in owner only:
- **Wallet card**, credit-card size (85.6 × 54 mm), with the QR code, "MEDICAL EMERGENCY · Scan with your
  camera", "Call 108 / 112" and the MediTag logo. A version with no name on it is the default.
- **Car sticker**, 80 mm square, made to be read through a windscreen: a big QR code and "Medical info · Scan".
- **Lock-screen wallpaper**, a PNG download sized for phones (1080 × 2400), with the QR placed in the lower
  middle so the clock and widgets don't cover it.
- Printing uses the browser's own print dialog (`@page` CSS), so there's no PDF library and nothing to install.
- Design rules as everywhere else: light only, periwinkle and navy, pastel accents, no gradients, no outside
  images. **The QR itself is navy on white** with a 4-module quiet zone, because pastel QR codes scan badly.

**Emergency page (`/e/[tagId]`)**: looks the same. QR links carry `?via=qr`, so the scan is logged as
"via QR" (NFC links opened in a browser stay "via web").

## Doctors

A QR code **never** gives a doctor access to the full history. A photo of a QR proves nothing about being
next to the patient, so the doctor flow still needs the physical NFC tap. This already holds today:
`decideAccess` in `web/src/server/core/access.ts` needs the chip's `nfcUid`, which a QR-only code doesn't have.
A test will pin this.

## Offline

A QR code needs internet to show anything. The NFC tag still works offline (with a "Verified" check) in the
Android app. **QR is a backup to NFC, not a replacement.** The website will say this next to the Create QR
code button.

## Technical changes

**Data (`tags/{tagId}`)**
- New field `kind: "nfc" | "qr"`. Older documents have no `kind`, so they're read as `"nfc"`.
- QR-only codes are created `active` straight away, with no `nfcUid` and **no** `tagSecrets` entry (there's
  no chip to lock).
- No Firestore rule or index changes: clients still can't write `tags`, and the owner can already read them.

**Server (`web/src/server/`)**
- `core/access.ts`: `MAX_ACTIVE_TAGS = 3` stays for NFC, plus a new `MAX_ACTIVE_QR = 1`. A pure
  `canAddTag(kind, activeTags)` function holds the limit rule and is unit-tested.
- `tags.ts`:
  - The limit check loads the owner's active tags (at most 4 documents) and counts by kind in code, so old
    documents with no `kind` count correctly.
  - New `createQrCode(uid, label)`: needs a filled-in profile and the free QR slot. Writes the tag as active
    and adds a `tag.qrCreated` audit entry.
  - `prepareTagRewrite` and `confirmTagWrite` refuse QR-only codes. `revokeTag` works for both kinds.
  - `publicEmergencyView` records `via: "qr"` when the page was opened from a QR link.
- New route `POST /api/tags/qr {label}`. It needs a Firebase ID token like the other tag routes and returns
  `{ tagId, url }`.

**Website (`web/src/`)**
- QR drawing: the `qrcode` npm package (MIT, free), used in the browser to build an SVG. Error correction
  level **Q**, so a scratched card still scans.
- Dashboard: QR button, Create QR code, QR badge.
- New print page with the three layouts and the wallpaper download (drawn on a `<canvas>`).
- Next.js 16 rules apply: read `web/node_modules/next/dist/docs/` first. Anything reading params goes inside
  `<Suspense>` or calls `await connection()`.

**Android app**: no change needed for this feature. Phone cameras open the link themselves.

## Tests and checks

- Unit tests for `canAddTag`: a 4th NFC tag is refused, a 2nd QR is refused, an NFC tag's QR is free, and old
  documents with no `kind` count as NFC.
- A test that a QR-only code can never pass `decideAccess`.
- A test that the QR SVG encodes exactly `<PUBLIC_BASE_URL>/e/<tagId>?via=qr`.
- `npm test`, `npm run typecheck`, `npm run lint` and `npm run build` all pass.
- In the browser preview: create a QR code, print preview the card and sticker, download the wallpaper, then
  revoke it and check `/e/<id>` shows "deactivated".
- **User, on real phones:** scan the printed card with the iPhone camera and with an Android camera, both from
  paper and from the lock screen.

## Out of scope (for later)

- A QR code that carries the signed data itself, for offline reading. It would be large and dense (about 600
  characters), hard to scan when small, and couldn't be revoked once printed.
- Listing QR codes inside the Android app.
- Ordering printed cards. Users print them themselves.
