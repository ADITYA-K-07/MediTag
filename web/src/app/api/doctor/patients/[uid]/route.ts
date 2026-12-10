import { handle, requireString, requireUser } from "@/server/http";
import { patientRecord } from "@/server/patients";

/** POST /api/doctor/patients/:uid → full profile and history (verified doctor with active access). Logged. */
export const POST = handle(async (req, ctx: RouteContext<"/api/doctor/patients/[uid]">) => {
  const user = await requireUser(req);
  return patientRecord(user, requireString((await ctx.params).uid, "uid"));
});
