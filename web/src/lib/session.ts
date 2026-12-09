"use client";

// How long a login lasts on this device. Medical data is sensitive and phones get shared, so by default a
// login ends when the browser session ends or after 30 minutes without activity. "Keep me logged in" on
// the login page opts out of both, for the user's own phone.

const KEEP_KEY = "mt-keep-signed-in";
const LAST_ACTIVE_KEY = "mt-last-active";
const IDLE_NOTE_KEY = "mt-idle-logout";

export const IDLE_LIMIT_MS = 30 * 60 * 1000;

const read = (store: Storage, key: string) => {
  try {
    return store.getItem(key);
  } catch {
    return null; // storage blocked (private mode, settings): fall back to the safe default
  }
};
const write = (store: Storage, key: string, value: string | null) => {
  try {
    if (value === null) store.removeItem(key);
    else store.setItem(key, value);
  } catch {}
};

export const keepsSignedIn = () => read(localStorage, KEEP_KEY) === "1";
export const setKeepSignedIn = (keep: boolean) => write(localStorage, KEEP_KEY, keep ? "1" : null);

export const markActive = () => write(localStorage, LAST_ACTIVE_KEY, String(Date.now()));

/** True when this login has been idle too long. A missing timestamp (older logins) starts the clock now. */
export function idleTooLong(now = Date.now()): boolean {
  if (keepsSignedIn()) return false;
  const last = Number(read(localStorage, LAST_ACTIVE_KEY));
  if (!last) {
    markActive();
    return false;
  }
  return now - last > IDLE_LIMIT_MS;
}

/** Shown once on the login page after an automatic logout. */
export const noteIdleLogout = () => write(sessionStorage, IDLE_NOTE_KEY, "1");
export function takeIdleLogoutNote(): boolean {
  const had = read(sessionStorage, IDLE_NOTE_KEY) === "1";
  write(sessionStorage, IDLE_NOTE_KEY, null);
  return had;
}

/** Forget this device's login choices (on log out). */
export function clearSessionPrefs() {
  write(localStorage, KEEP_KEY, null);
  write(localStorage, LAST_ACTIVE_KEY, null);
}
