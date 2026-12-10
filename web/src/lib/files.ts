"use client";

import type { FileRef } from "@/server/core/records";
import { callApi } from "./apiClient";

export const ACCEPTED_FILES = "application/pdf,image/jpeg,image/png,image/webp,image/heic";
export const MAX_FILE_BYTES = 20 * 1024 * 1024;

/**
 * Uploads one file to the private Supabase bucket: the server hands out a one-off signed upload URL
 * (POST /api/files/upload), the browser sends the bytes straight to storage, and we keep only the path.
 */
export async function uploadFile(file: File, purpose: "record" | "licence" = "record"): Promise<FileRef> {
  if (file.size > MAX_FILE_BYTES) throw new Error(`${file.name} is over 20 MB.`);
  const type = file.type || "application/octet-stream";
  const { path, signedUrl } = await callApi<{ path: string; signedUrl: string }>("/api/files/upload", {
    fileName: file.name,
    contentType: type,
    size: file.size,
    purpose,
  });
  const res = await fetch(signedUrl, { method: "PUT", headers: { "content-type": type, "x-upsert": "false" }, body: file });
  if (!res.ok) throw new Error(`Couldn't upload ${file.name}. Check your connection and try again.`);
  return { path, name: file.name, type, size: file.size };
}

/** Opens a file in a new tab through a 5-minute signed link (owner, granted doctor or admin). */
export async function openFile(path: string) {
  // Open the tab first (inside the click) so phone browsers don't block it as a pop-up.
  const tab = window.open("about:blank", "_blank");
  try {
    const { url } = await callApi<{ url: string }>("/api/files/download", { path });
    if (tab) tab.location.href = url;
    else window.location.href = url;
  } catch (e) {
    tab?.close();
    throw e;
  }
}

export const fileSize = (bytes: number) => (bytes < 1024 * 1024 ? `${Math.max(1, Math.round(bytes / 1024))} KB` : `${(bytes / 1024 / 1024).toFixed(1)} MB`);
