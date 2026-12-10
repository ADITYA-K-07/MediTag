import { handle, requireUser } from "@/server/http";
import { listMyPatients } from "@/server/patients";

/** POST /api/doctor/patients → patients this doctor can open right now (tapped in the last 24 h). */
export const POST = handle(async (req) => listMyPatients(await requireUser(req)));
