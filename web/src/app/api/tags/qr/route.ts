import { handle, readJson, requireUser } from "@/server/http";
import { createQrCode } from "@/server/tags";

/** POST /api/tags/qr {label?} → a QR-only code (citizen, website). Max 1 active; returns { tagId, url }. */
export const POST = handle(async (req) => {
  const user = await requireUser(req);
  const body = await readJson(req);
  const label = typeof body.label === "string" && body.label.trim() ? body.label.trim().slice(0, 40) : "QR code";
  return createQrCode(user.uid, label);
});
