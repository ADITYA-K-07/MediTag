import "server-only";
import { randomUUID } from "node:crypto";
import { createClient } from "@supabase/supabase-js";
import type { DecodedIdToken } from "firebase-admin/auth";
import { audit } from "./activity";
import { hasActiveGrant, isVerifiedDoctor } from "./doctors";
import { env } from "./env";
import { ApiError, badRequest, forbidden } from "./http";

// Medical files live in a PRIVATE Supabase Storage bucket (free tier). Clients never get bucket
// credentials: they get a one-off signed upload URL, and download links valid for 5 minutes.

const MAX_BYTES = 20 * 1024 * 1024;
const ALLOWED_TYPES = /^(application\/pdf|image\/(jpeg|png|webp|heic))$/;
const DOWNLOAD_SECONDS = 5 * 60;

/** Supabase unreachable (free projects pause after a week without use) → a clear 503 instead of a 500. */
function storageError(error: unknown): never {
  console.error("Supabase Storage error", error);
  throw new ApiError(503, "File storage is unavailable right now. Try again in a few minutes.");
}

const bucket = () =>
  createClient(env.supabaseUrl(), env.supabaseServiceKey(), { auth: { persistSession: false } }).storage.from(env.supabaseBucket());

/** "record": a citizen's medical file, in `<uid>/`. "licence": a doctor's registration proof, in `doctorDocs/<uid>/`. */
export type UploadPurpose = "record" | "licence";

const LICENCE_PREFIX = "doctorDocs";

/** Get a signed URL to upload one file into the caller's own folder. Store the returned path on the record. */
export async function createUploadUrl(uid: string, fileName: string, contentType: string, size: number, purpose: UploadPurpose = "record") {
  if (!ALLOWED_TYPES.test(contentType)) throw badRequest("Only PDF and image files can be uploaded.");
  if (!Number.isInteger(size) || size <= 0 || size > MAX_BYTES) throw badRequest("Files must be under 20 MB.");
  const safeName = fileName.replace(/[^A-Za-z0-9._-]+/g, "_").slice(-80) || "file";
  const folder = purpose === "licence" ? `${LICENCE_PREFIX}/${uid}` : uid;
  const path = `${folder}/${randomUUID()}-${safeName}`;
  const { data, error } = await bucket().createSignedUploadUrl(path).catch(storageError);
  if (error) storageError(error);
  return { path: data.path, signedUrl: data.signedUrl };
}

/**
 * A short-lived download link. Medical files: the owner, or a verified doctor with an active grant.
 * Doctor licences: the doctor who uploaded it, or an admin reviewing the application.
 */
export async function createDownloadUrl(user: DecodedIdToken, path: string) {
  if (path.includes("..") || path.startsWith("/")) throw badRequest("Invalid file path.");
  const parts = path.split("/");
  if (parts[0] === LICENCE_PREFIX) {
    if (!parts[1] || (parts[1] !== user.uid && user.role !== "admin")) throw forbidden("You don't have access to this file.");
    const { data, error } = await bucket().createSignedUrl(path, DOWNLOAD_SECONDS).catch(storageError);
    if (error) storageError(error);
    return { url: data.signedUrl, expiresInSeconds: DOWNLOAD_SECONDS };
  }
  const patientUid = parts[0];
  if (!patientUid) throw badRequest("Invalid file path.");
  const isOwner = user.uid === patientUid;
  if (!isOwner && !(isVerifiedDoctor(user) && (await hasActiveGrant(user.uid, patientUid)))) {
    throw forbidden("You don't have access to this file.");
  }
  const { data, error } = await bucket().createSignedUrl(path, DOWNLOAD_SECONDS).catch(storageError);
  if (error) storageError(error);
  if (!isOwner) await audit({ actorUid: user.uid, action: "file.viewed", targetUid: patientUid, extra: { path } });
  return { url: data.signedUrl, expiresInSeconds: DOWNLOAD_SECONDS };
}

/** Every file a user uploaded (medical files and any doctor licence), for "Delete my account". */
export async function deleteUserFiles(uid: string) {
  const store = bucket();
  for (const folder of [uid, `${LICENCE_PREFIX}/${uid}`]) {
    const { data, error } = await store.list(folder, { limit: 1000 });
    if (error) throw error;
    const paths = (data ?? []).filter((f) => f.id).map((f) => `${folder}/${f.name}`);
    if (paths.length) {
      const { error: removeError } = await store.remove(paths);
      if (removeError) throw removeError;
    }
  }
}
