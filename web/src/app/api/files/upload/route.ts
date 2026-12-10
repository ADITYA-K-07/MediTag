import { createUploadUrl } from "@/server/files";
import { handle, readJson, requireString, requireUser } from "@/server/http";

/** POST /api/files/upload {fileName, contentType, size, purpose?} → signed URL for one medical file or doctor licence. */
export const POST = handle(async (req) => {
  const user = await requireUser(req);
  const body = await readJson(req);
  const purpose = body.purpose === "licence" ? "licence" : "record";
  return createUploadUrl(user.uid, requireString(body.fileName, "fileName"), requireString(body.contentType, "contentType"), Number(body.size), purpose);
});
