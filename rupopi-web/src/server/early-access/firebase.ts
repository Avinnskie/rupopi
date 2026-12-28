import "server-only";

import { cert, getApp, getApps, initializeApp, type App } from "firebase-admin/app";
import { getAuth, type Auth } from "firebase-admin/auth";
import { getFirestore, type Firestore } from "firebase-admin/firestore";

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
