"use client";

import { getApps, initializeApp } from "firebase/app";
import { getAuth } from "firebase/auth";
import { clearIndexedDbPersistence, initializeFirestore, persistentLocalCache, persistentMultipleTabManager, terminate, type Firestore } from "firebase/firestore";

// Browser-side Firebase (Spark plan: Auth + Firestore). Only account pages import this, so the public
// scan and emergency pages never download the Firebase SDK.
const config = {
  apiKey: process.env.NEXT_PUBLIC_FIREBASE_API_KEY,
  authDomain: process.env.NEXT_PUBLIC_FIREBASE_AUTH_DOMAIN,
  projectId: process.env.NEXT_PUBLIC_FIREBASE_PROJECT_ID,
  appId: process.env.NEXT_PUBLIC_FIREBASE_APP_ID,
};

export const firebaseConfigured = Boolean(config.apiKey && config.projectId);

const app = () => getApps()[0] ?? initializeApp(config);

export const auth = () => getAuth(app());

let firestore: Firestore | undefined;
/** Firestore with an offline cache: edits made without signal sync when the connection returns. */
export const db = () =>
  (firestore ??= initializeFirestore(app(), {
    localCache: persistentLocalCache({ tabManager: persistentMultipleTabManager() }),
    ignoreUndefinedProperties: true,
  }));

/**
 * On log out: drop the offline copy of the user's profile and records from this browser, so the next
 * person on a shared phone can't read it from the cache. The next db() call starts a fresh client.
 */
export async function clearLocalData() {
  const current = firestore;
  if (!current) return;
  firestore = undefined;
  try {
    await terminate(current);
    await clearIndexedDbPersistence(current);
  } catch (e) {
    console.warn("Could not clear the offline cache", e);
  }
}
