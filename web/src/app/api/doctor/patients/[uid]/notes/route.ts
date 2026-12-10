import { handle, readJson, requireString, requireUser } from "@/server/http";
import { addDoctorNote } from "@/server/patients";

/** POST /api/doctor/patients/:uid/notes {title, text} → add a clinical note (verified doctor with active access). */
export const POST = handle(async (req, ctx: RouteContext<"/api/doctor/patients/[uid]/notes">) => {
  const user = await requireUser(req);
  const body = await readJson(req);
  const text = typeof body.text === "string" ? body.text : "";
  return addDoctorNote(user, requireString((await ctx.params).uid, "uid"), requireString(body.title, "title"), text);
});
