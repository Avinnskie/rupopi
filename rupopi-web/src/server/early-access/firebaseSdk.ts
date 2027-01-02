import "server-only";

import admin from "firebase-admin";

export type App = admin.app.App;
export type Auth = admin.auth.Auth;
export type Firestore = admin.firestore.Firestore;
export type CollectionReference = admin.firestore.CollectionReference;
export type DocumentReference = admin.firestore.DocumentReference;
export type DocumentSnapshot = admin.firestore.DocumentSnapshot;
export type Transaction = admin.firestore.Transaction;

/**
 * Semua impor runtime `firebase-admin` disatukan lewat entrypoint CJS root
 * (`firebase-admin/lib/index.js`) agar Turbopack di Next.js 16 memakai `require()`
 * langsung tanpa symlink ESM ber-hash (`.next/node_modules/firebase-admin-<hash>`)
 * yang rentan gagal di serverless Vercel, sekaligus bebas error `ERR_REQUIRE_ESM`.
 */
export type FieldValue = admin.firestore.FieldValue;
export const FieldValue = admin.firestore.FieldValue;
export type Timestamp = admin.firestore.Timestamp;
export const Timestamp = admin.firestore.Timestamp;

export function cert(serviceAccount: admin.ServiceAccount): admin.credential.Credential {
  return admin.credential.cert(serviceAccount);
}

export function getApps(): App[] {
  return admin.apps.filter((app): app is App => app !== null);
}

export function getApp(name?: string): App {
  return admin.app(name);
}

export function initializeApp(options?: admin.AppOptions, name?: string): App {
  return admin.initializeApp(options, name);
}

export function getAuth(app?: App): Auth {
  return admin.auth(app);
}

export function getFirestore(app?: App): Firestore {
  return admin.firestore(app);
}
