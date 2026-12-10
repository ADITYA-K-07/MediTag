import { deleteAccount } from "@/server/accounts";
import { badRequest, handle, readJson, requireUser } from "@/server/http";

/** POST /api/account/delete {confirm: "DELETE"} → permanently delete the caller's account and data. */
export const POST = handle(async (req) => {
  const user = await requireUser(req);
  const body = await readJson(req);
  if (body.confirm !== "DELETE") throw badRequest('Type DELETE to confirm.');
  return deleteAccount(user.uid);
});
