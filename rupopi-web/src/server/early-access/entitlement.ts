import "server-only";

import { newToken } from "./crypto";

import { cert, getApp, getApps, initializeApp, type App } from "firebase-admin/app";
import { getAuth, type Auth } from "firebase-admin/auth";
import { FieldValue, getFirestore, type CollectionReference, type Firestore } from "firebase-admin/firestore";

import type { Cohort } from "@/lib/early-access/options";

import { isEmulator, projectId as earlyAccessProjectId } from "./config";
import { Problem } from "./problem";

const FINANCE_APP_NAME = "rupopi-finance-entitlement";

const env = (name: string): string => process.env[name]?.trim() ?? "";

const financeProjectId = isEmulator
  ? env("FINANCE_ADMIN_PROJECT_ID") || earlyAccessProjectId
  : env("FINANCE_ADMIN_PROJECT_ID");

const financeCredentials = {
  clientEmail: env("FINANCE_ADMIN_CLIENT_EMAIL"),
  privateKey: env("FINANCE_ADMIN_PRIVATE_KEY").replace(/\\n/g, "\n"),
};

/**
 * Benar bila jembatan server ke proyek Firebase keuangan (`sakuflow-42219`)
 * dikonfigurasi dengan service account terpisah (atau berjalan di emulator).
 * Kredensial ini hanya hidup di server dan tidak pernah dikirim ke browser.
 */
export const isFinanceBridgeReady = (): boolean =>
  isEmulator || Boolean(financeProjectId && financeCredentials.clientEmail && financeCredentials.privateKey);

function financeApp(): App {
  if (!isFinanceBridgeReady()) {
    throw new Problem(503, "Jembatan akses ke proyek aplikasi keuangan belum dikonfigurasi.");
  }
  if (getApps().some((a) => a.name === FINANCE_APP_NAME)) return getApp(FINANCE_APP_NAME);
  return initializeApp(
    isEmulator
      ? { projectId: financeProjectId }
      : {
          projectId: financeProjectId,
          credential: cert({ projectId: financeProjectId, ...financeCredentials }),
        },
    FINANCE_APP_NAME
  );
}

const financeDb = (): Firestore => getFirestore(financeApp());
const financeAuth = (): Auth => getAuth(financeApp());

export type BetaEntitlementStatus = "active" | "suspended" | "revoked";

export interface VerifiedFinanceUser {
  uid: string;
  email: string;
  emailVerified: boolean;
  authTime: number;
}

export interface EntitlementSyncResult {
  synced: boolean;
  reason?: "not_configured";
  /**
   * Custom token segar untuk klien yang baru menukar undangan atau memindahkan
   * perangkat aktif, sehingga klien sah tetap memiliki sesi aktif setelah
   * `revokeRefreshTokens(uid)` memutus refresh token sesi lama.
   */
  customToken?: string;
}

export interface FinancePurgeResult {
  synced: boolean;
  deletedFinanceDocs: number;
  deletedBetaAccess: boolean;
  deletedAuthUser: boolean;
}

/**
 * Memverifikasi Firebase ID token milik peserta pada proyek aplikasi keuangan.
 * Memeriksa status pencabutan token (checkRevoked = true) dan email terverifikasi.
 */
export async function verifyFinanceUserToken(idToken: string): Promise<VerifiedFinanceUser> {
  if (!idToken || idToken.length > 8192) {
    throw new Problem(401, "Token akun tidak valid.");
  }
  try {
    const decoded = await financeAuth().verifyIdToken(idToken, true);
    const email = decoded.email?.trim().toLowerCase() ?? "";
    if (!email) {
      throw new Problem(400, "Akun ini belum memiliki alamat email.");
    }
    return {
      uid: decoded.uid,
      email,
      emailVerified: decoded.email_verified === true,
      authTime: typeof decoded.auth_time === "number" ? decoded.auth_time : 0,
    };
  } catch (error) {
    if (error instanceof Problem) throw error;
    throw new Problem(401, "Sesi akun tidak valid atau sudah kedaluwarsa. Masuk ulang dulu.");
  }
}

// Identitas sesi hanya diberikan lewat custom token. Klaim akun Firebase
// diwarisi setiap login, sehingga tidak boleh dipakai sebagai bukti sesi.
export async function syncFinanceEntitlement(params: {
  uid: string;
  status: BetaEntitlementStatus;
  cohort: Cohort | null;
  registrationId: string;
  activeDeviceId?: string | null;
  preserveDeviceId?: boolean;
  mintCustomToken?: boolean;
}): Promise<EntitlementSyncResult> {
  if (!isFinanceBridgeReady()) {
    return { synced: false, reason: "not_configured" };
  }

  const ref = financeDb().collection("beta_access").doc(params.uid);
  const existing = await ref.get();
  const nextDeviceId = params.preserveDeviceId
    ? ((existing.get("activeDeviceId") as string | null | undefined) ?? null)
    : (params.activeDeviceId ?? null);

  const payload: Record<string, unknown> = {
    status: params.status,
    cohort: params.cohort ?? "batch-1",
    registrationId: params.registrationId,
    activeDeviceId: params.status === "active" ? nextDeviceId : null,
    maxDevices: 1,
    internalDev: false,
    updatedAt: FieldValue.serverTimestamp(),
  };

  if (!existing.exists) {
    payload.grantedAt = FieldValue.serverTimestamp();
  }
  const sessionId = params.mintCustomToken && nextDeviceId ? newToken() : null;
  if (params.status !== "active" || !params.preserveDeviceId) {
    payload.sessionId = sessionId;
    payload.sessionMinAuthTime = sessionId ? Math.floor(Date.now() / 1000) - 5 : null;
  }
  payload.revokedAt = params.status === "revoked" ? FieldValue.serverTimestamp() : null;
  await financeDb().runTransaction(async (tx) => {
    const current = await tx.get(ref);
    if (current.get("status") === "deleting") throw new Problem(409, "Akun sedang dihapus.");
    tx.set(ref, payload, { merge: true });
  });

  const auth = financeAuth();
  const user = await auth.getUser(params.uid);
  const claims = { ...user.customClaims };
  delete claims.activeDeviceId;
  delete claims.sessionId;
  await auth.setCustomUserClaims(params.uid, {
    ...claims,
    betaAccess: params.status === "active",
    betaCohort: params.cohort ?? "batch-1",
  });
  if (params.status !== "active") await auth.revokeRefreshTokens(params.uid);
  const customToken = sessionId
    ? await auth.createCustomToken(params.uid, { sessionId, activeDeviceId: nextDeviceId })
    : undefined;
  return { synced: true, ...(customToken ? { customToken } : {}) };
}

// Rotasi sesi juga berlaku untuk pengikatan ulang pada instalasi yang sama.
export async function syncFinanceActiveDevice(params: {
  uid: string;
  activeDeviceId: string | null;
  mintCustomToken?: boolean;
}): Promise<EntitlementSyncResult> {
  if (!isFinanceBridgeReady()) {
    return { synced: false, reason: "not_configured" };
  }

  const ref = financeDb().collection("beta_access").doc(params.uid);
  const sessionId = params.mintCustomToken && params.activeDeviceId ? newToken() : null;
  await financeDb().runTransaction(async (tx) => {
    const existing = await tx.get(ref);
    if (existing.get("status") !== "active") {
      throw new Problem(403, "Akses beta akun ini sedang tidak aktif.");
    }
    tx.update(ref, {
      activeDeviceId: params.activeDeviceId,
      sessionId,
      sessionMinAuthTime: sessionId ? Math.floor(Date.now() / 1000) - 5 : null,
      updatedAt: FieldValue.serverTimestamp(),
    });
  });

  const auth = financeAuth();
  await auth.revokeRefreshTokens(params.uid);
  const customToken = sessionId
    ? await auth.createCustomToken(params.uid, { sessionId, activeDeviceId: params.activeDeviceId })
    : undefined;
  return { synced: true, ...(customToken ? { customToken } : {}) };
}

async function deleteCollectionChunked(col: CollectionReference): Promise<number> {
  let deleted = 0;
  while (true) {
    const snap = await col.limit(350).get();
    if (snap.empty) break;
    const batch = financeDb().batch();
    for (const doc of snap.docs) {
      batch.delete(doc.ref);
    }
    await batch.commit();
    deleted += snap.size;
  }
  return deleted;
}

/**
 * Menghapus tuntas seluruh data keuangan akun pada proyek Finance:
 * semua subkoleksi `/users/{uid}/**` (termasuk `/users/{uid}/meta/summary` dan
 * `savings_goals/{goalId}/contributions/{id}`), dompet bersama milik tunggal /
 * keluar dari dompet bersama multi-anggota, dokumen `/beta_access/{uid}`, serta
 * akun Firebase Auth. Bekerja bahkan untuk akun yang akses betanya dicabut/ditangguhkan.
 */
export async function purgeFinanceAccountByUid(uid: string): Promise<FinancePurgeResult> {
  if (!isFinanceBridgeReady()) {
    throw new Problem(503, "Jembatan akses ke proyek aplikasi keuangan belum dikonfigurasi.");
  }

  const db = financeDb();
  const betaRef = db.collection("beta_access").doc(uid);
  // Tutup akses sebelum membaca koleksi agar penulisan tertunda tidak
  // mengisi ulang data yang sudah dihapus.
  await betaRef.set({ status: "deleting", sessionId: null, activeDeviceId: null }, { merge: true });
  const userRef = db.collection("users").doc(uid);
  let deletedFinanceDocs = 0;

  // 1. Hapus contributions di bawah setiap savings_goal lebih dulu.
  const goalsSnap = await userRef.collection("savings_goals").get();
  for (const goalDoc of goalsSnap.docs) {
    deletedFinanceDocs += await deleteCollectionChunked(goalDoc.ref.collection("contributions"));
  }

  // 2. Hapus seluruh subkoleksi pengguna termasuk `/users/{uid}/meta` (`summary`).
  for (const sub of [
    "savings_goals",
    "wallets",
    "transactions",
    "budgets",
    "bills_debts",
    "entrusted_funds",
    "planned_purchases",
    "split_bills",
    "meta",
  ]) {
    deletedFinanceDocs += await deleteCollectionChunked(userRef.collection(sub));
  }

  const userDocSnap = await userRef.get();
  if (userDocSnap.exists) {
    await userRef.delete();
    deletedFinanceDocs += 1;
  }

  // 3. Tangani dompet bersama: hapus jika tinggal sendiri, atau keluar & samarkan nama.
  // Termasuk mantan anggota. Skala beta kecil dan kunci members dinamis.
  const sharedSnap = await db.collection("shared_wallets").get();
  for (const walletDoc of sharedSnap.docs) {
    const data = walletDoc.data();
    const members = Array.isArray(data.memberIds) ? (data.memberIds as string[]) : [];
    if (!members.includes(uid) && !Object.hasOwn(data.members ?? {}, uid)) continue;
    const remaining = members.filter((id) => id !== uid);
    if (remaining.length === 0) {
      deletedFinanceDocs += await deleteCollectionChunked(walletDoc.ref.collection("entries"));
      await walletDoc.ref.delete();
      deletedFinanceDocs += 1;
    } else {
      // Pertahankan catatan peserta lain dan jumlah per orang. Ganti UID
      // dengan penanda acak yang hanya berlaku di dompet ini.
      const formerId = `deleted_${newToken()}`;
      const entries = walletDoc.ref.collection("entries").where("createdBy", "==", uid);
      while (true) {
        const page = await entries.limit(350).get();
        if (page.empty) break;
        const batch = db.batch();
        for (const entry of page.docs) batch.update(entry.ref, { createdBy: formerId });
        await batch.commit();
      }
      await walletDoc.ref.update({
        memberIds: FieldValue.arrayRemove(uid),
        [`members.${uid}`]: FieldValue.delete(),
        [`members.${formerId}`]: {
          name: "Akun dihapus",
          joinedAt: data.members?.[uid]?.joinedAt ?? FieldValue.serverTimestamp(),
          leftAt: FieldValue.serverTimestamp(),
        },
        ...(data.ownerId === uid ? { ownerId: remaining[0] } : {}),
        updatedAt: FieldValue.serverTimestamp(),
      });
    }
  }

  // 4. Hapus dokumen otorisasi `/beta_access/{uid}`.
  const invitations = await db.collection("wallet_invites").where("createdBy", "==", uid).get();
  for (const invite of invitations.docs) {
    await invite.ref.delete();
    deletedFinanceDocs++;
  }
  await betaRef.delete();

  // 5. Hapus akun Firebase Auth (idempoten bila sudah terhapus).
  let deletedAuthUser = false;
  try {
    await financeAuth().deleteUser(uid);
    deletedAuthUser = true;
  } catch (err) {
    const code = (err as { code?: string })?.code;
    if (code !== "auth/user-not-found") throw err;
    deletedAuthUser = true;
  }

  return {
    synced: true,
    deletedFinanceDocs,
    deletedBetaAccess: true,
    deletedAuthUser,
  };
}

/** Membaca status dokumen `/beta_access/{uid}` di proyek keuangan (untuk uji & verifikasi). */
export async function readFinanceEntitlement(uid: string): Promise<Record<string, unknown> | null> {
  if (!isFinanceBridgeReady()) return null;
  const snap = await financeDb().collection("beta_access").doc(uid).get();
  return snap.exists ? (snap.data() as Record<string, unknown>) : null;
}

/** Mencari UID Firebase Auth di proyek keuangan berdasarkan alamat email. */
export async function findFinanceUidByEmail(email: string): Promise<string | null> {
  if (!isFinanceBridgeReady()) throw new Problem(503, "Jembatan akses keuangan belum dikonfigurasi.");
  try {
    const user = await financeAuth().getUserByEmail(email.trim().toLowerCase());
    return user.uid;
  } catch (err) {
    if ((err as { code?: string }).code !== "auth/user-not-found") throw err;
    return null;
  }
}
