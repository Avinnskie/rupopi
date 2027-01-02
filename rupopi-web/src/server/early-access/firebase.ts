import "server-only";

import { cert, getApp, getApps, getAuth, getFirestore, initializeApp, type App, type Auth, type Firestore } from "./firebaseSdk";

import { credentials, isEmulator, isStorageReady, projectId } from "./config";
import { Problem } from "./problem";

const NAME = "early-access";

function app(): App {
  if (!isStorageReady) throw new Problem(503, "Penyimpanan Early Access belum disiapkan.");
  if (getApps().some((a) => a.name === NAME)) return getApp(NAME);
  return initializeApp(
    isEmulator ? { projectId } : { projectId, credential: cert({ projectId, ...credentials }) },
    NAME
  );
}

export const db = (): Firestore => getFirestore(app());
export const auth = (): Auth => getAuth(app());
