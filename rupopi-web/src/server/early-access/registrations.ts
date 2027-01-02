import "server-only";

import {
  FieldValue,
  Timestamp,
  type DocumentReference,
  type DocumentSnapshot,
  type Transaction,
} from "firebase-admin/firestore";

import { RETENTION } from "@/lib/early-access/notice";
import {
  COHORTS,
  DEFAULT_CAPACITY,
  SEATED,
  TRANSITIONS,
  type Cohort,
  type Status,
} from "@/lib/early-access/options";
import type { AdminRegistration, AuditEntry, ParticipantView, Quota } from "@/lib/early-access/types";
import type { Registration } from "@/lib/early-access/validate";

import { maxSeats } from "./config";
import { emailHint, emailKey, hashToken, newToken } from "./crypto";
import {
  findFinanceUidByEmail,
  purgeFinanceAccountByUid,
  syncFinanceActiveDevice,
  syncFinanceEntitlement,
  verifyFinanceUserToken,
  type EntitlementSyncResult,
  type FinancePurgeResult,
} from "./entitlement";
import { deleteResearchUserById, purgeExpiredTelemetry } from "./telemetry";
import { db } from "./firebase";
import { Problem } from "./problem";

const DAY = 86_400_000;
const VERIFY_DAYS = 7;
const INVITE_DAYS = 7;
const REAUTH_WINDOW_SEC = 5 * 60;
const LIST_LIMIT = 1000;
const DEVICE_ID_RE = /^[A-Za-z0-9_-]{16,64}$/;

const registrations = () => db().collection("registrations");
const emails = () => db().collection("emailIndex");
const audits = () => db().collection("auditLog");
const quotaRef = () => db().collection("settings").doc("quota");

interface Stored {
  // Kosong kalau datanya sudah dihapus tetapi kursinya masih terpakai.
  answers: Omit<Registration, "email" | "nickname"> | null;
  nickname: string;
  email: string;
  emailKey: string;
  status: Status;
  cohort: Cohort | null;
  holdsSeat: boolean;
  manageHash: string;
  verifyHash: string | null;
  verifyExpiresAt: Timestamp | null;
  verifiedAt: Timestamp | null;
  inviteHash?: string | null;
  inviteExpiresAt?: Timestamp | null;
  inviteRedeemedAt?: Timestamp | null;
  firebaseUid?: string | null;
  activeDeviceId?: string | null;
  deviceRegisteredAt?: Timestamp | null;
  researchConsent?: boolean;
  createdAt: Timestamp;
  statusAt: Timestamp;
  purgeAfter: Timestamp | null;
}

// -------------------------------------------------------------------- Kuota

const EMPTY_QUOTA: Quota = {
  total: Math.min(DEFAULT_CAPACITY.total, maxSeats),
  capacity: { "batch-1": DEFAULT_CAPACITY["batch-1"], "batch-2": DEFAULT_CAPACITY["batch-2"] },
  used: { "batch-1": 0, "batch-2": 0 },
  ceiling: maxSeats,
};

const toQuota = (snap: DocumentSnapshot): Quota =>
  snap.exists ? { ...(snap.data() as Omit<Quota, "ceiling">), ceiling: maxSeats } : EMPTY_QUOTA;

const usedSeats = (quota: Quota): number => COHORTS.reduce((sum, c) => sum + quota.used[c.value], 0);

function writeQuota(tx: Transaction, quota: Quota): void {
  tx.set(quotaRef(), { total: quota.total, capacity: quota.capacity, used: quota.used });
}

const withSeat = (quota: Quota, cohort: Cohort, change: 1 | -1): Quota => ({
  ...quota,
  used: { ...quota.used, [cohort]: Math.max(0, quota.used[cohort] + change) },
});

function assertSeat(quota: Quota, cohort: Cohort, isMove = false): void {
  if (!isMove && usedSeats(quota) >= Math.min(quota.total, maxSeats)) {
    throw new Problem(409, `Kuota ${quota.total} peserta sudah penuh.`);
  }
  if (quota.used[cohort] >= quota.capacity[cohort]) {
    const label = COHORTS.find((c) => c.value === cohort)?.label;
    throw new Problem(409, `${label} sudah penuh. Pilih batch lain atau ubah kuotanya.`);
  }
}

// ----------------------------------------------------------------- Pembantu

/** Jejak perubahan. Isinya kode saja, tanpa email atau nama peserta. */
function audit(tx: Transaction, entry: Omit<AuditEntry, "at" | "id">): void {
  tx.create(audits().doc(), { ...entry, at: FieldValue.serverTimestamp() });
}

const inDays = (from: number, days: number): Timestamp => Timestamp.fromMillis(from + days * DAY);

function purgeDate(status: Status, createdAt: Timestamp, now: number): Timestamp {
  switch (status) {
    case "rejected":
    case "revoked":
    case "withdrawn":
      return inDays(now, RETENTION.closed);
    case "activated":
    case "suspended":
      return inDays(now, RETENTION.pilot + RETENTION.afterPilot);
    default:
      return inDays(Math.max(createdAt.toMillis(), SEATED.includes(status) ? now : 0), RETENTION.waiting);
  }
}

function dataOf(snap: DocumentSnapshot): Stored {
  if (!snap.exists) throw new Problem(404, "Pendaftaran ini sudah tidak ada.");
  return snap.data() as Stored;
}

function toAdmin(id: string, data: Stored): AdminRegistration {
  const now = Date.now();
  const inviteExp = data.inviteExpiresAt?.toMillis() ?? null;
  return {
    id,
    isErased: data.answers === null,
    answers: data.answers && {
      platform: data.answers.platform,
      method: data.answers.method,
      frequency: data.answers.frequency,
      obstacles: data.answers.obstacles,
      features: data.answers.features,
      commitment: data.answers.commitment,
      interview: data.answers.interview,
    },
    nickname: data.nickname,
    email: data.email,
    status: data.status,
    cohort: data.cohort,
    holdsSeat: data.holdsSeat,
    isVerified: data.verifiedAt !== null,
    isLinkPending: data.verifyHash !== null && (data.verifyExpiresAt?.toMillis() ?? 0) > now,
    hasInvitePending: Boolean(data.inviteHash) && (inviteExp ?? 0) > now,
    inviteExpiresAt: inviteExp,
    activatedUid: data.firebaseUid ?? null,
    hasActiveDevice: Boolean(data.activeDeviceId),
    deviceRegisteredAt: data.deviceRegisteredAt?.toMillis() ?? null,
    researchConsent: data.researchConsent ?? true,
    createdAt: data.createdAt.toMillis(),
    statusAt: data.statusAt.toMillis(),
    purgeAfter: data.purgeAfter?.toMillis() ?? null,
  };
}

const toParticipant = (data: Stored): ParticipantView => ({
  nickname: data.nickname,
  emailHint: emailHint(data.email),
  status: data.status,
  isVerified: data.verifiedAt !== null,
  createdAt: data.createdAt.toMillis(),
});

/**
 * Menghapus data orangnya. Kalau ia sudah sempat diundang, kursinya tetap
 * tercatat (tanpa identitas) sampai admin memastikan aksesnya sudah dicabut.
 */
function eraseIn(tx: Transaction, ref: DocumentReference, data: Stored, quota: Quota, actor: string): void {
  const keepsSeat = data.holdsSeat && data.status !== "approved";
  if (data.holdsSeat && !keepsSeat && data.cohort) writeQuota(tx, withSeat(quota, data.cohort, -1));
  if (data.emailKey) tx.delete(emails().doc(data.emailKey));
  if (keepsSeat) {
    const now = Timestamp.now();
    tx.set(ref, {
      answers: null,
      nickname: "",
      email: "",
      emailKey: "",
      status: "withdrawn",
      cohort: data.cohort,
      holdsSeat: true,
      manageHash: "",
      verifyHash: null,
      verifyExpiresAt: null,
      verifiedAt: null,
      inviteHash: null,
      inviteExpiresAt: null,
      inviteRedeemedAt: data.inviteRedeemedAt ?? null,
      firebaseUid: data.firebaseUid ?? null,
      activeDeviceId: null,
      deviceRegisteredAt: null,
      researchConsent: false,
      createdAt: data.createdAt,
      statusAt: now,
      purgeAfter: null,
    } satisfies Stored);
  } else {
    tx.delete(ref);
  }
  audit(tx, { actor, action: "erase", registration: ref.id, from: data.status, to: null, cohort: data.cohort });
}

// ----------------------------------------------------------------- Pendaftar

/**
 * Menyimpan pendaftaran. Email yang sudah terdaftar tidak menimpa apa pun, dan
 * jawabannya sama saja, supaya form ini tidak bisa dipakai untuk mengecek
 * siapa saja yang mendaftar.
 */
export async function register(value: Registration, manageToken: string): Promise<void> {
  const { email, nickname, ...answers } = value;
  const key = emailKey(email);
  await db().runTransaction(async (tx) => {
    const index = await tx.get(emails().doc(key));
    const previousId = index.get("registration") as string | undefined;
    const previous = previousId ? await tx.get(registrations().doc(previousId)) : null;

    if (previous?.exists) {
      const old = previous.data() as Stored;
      const isBack = old.status === "withdrawn" && !old.holdsSeat;
      if (!isBack) {
        const isRetry = old.manageHash === hashToken(manageToken);
        if (!isRetry) {
          audit(tx, { actor: "form", action: "duplicate", registration: previous.id, from: null, to: null, cohort: null });
        }
        return;
      }
      tx.delete(previous.ref);
    }

    const ref = registrations().doc();
    const now = Timestamp.now();
    tx.create(ref, {
      answers,
      nickname,
      email,
      emailKey: key,
      status: "pending_review",
      cohort: null,
      holdsSeat: false,
      manageHash: hashToken(manageToken),
      verifyHash: null,
      verifyExpiresAt: null,
      verifiedAt: null,
      inviteHash: null,
      inviteExpiresAt: null,
      inviteRedeemedAt: null,
      firebaseUid: null,
      activeDeviceId: null,
      deviceRegisteredAt: null,
      researchConsent: true,
      createdAt: now,
      statusAt: now,
      purgeAfter: purgeDate("pending_review", now, now.toMillis()),
    } satisfies Stored);
    tx.set(emails().doc(key), { registration: ref.id });
    audit(tx, { actor: "form", action: "register", registration: ref.id, from: null, to: "pending_review", cohort: null });
  });
}

const UNKNOWN_LINK = "Tautan ini tidak dikenal. Kalau pernah mendaftar lebih dari sekali, pakai tautan yang pertama.";

async function byManageToken(tx: Transaction, token: string): Promise<[DocumentReference, Stored]> {
  const found = await tx.get(registrations().where("manageHash", "==", hashToken(token)).limit(1));
  if (found.empty) throw new Problem(404, UNKNOWN_LINK);
  return [found.docs[0].ref, found.docs[0].data() as Stored];
}

export const viewByToken = (token: string): Promise<ParticipantView> =>
  db().runTransaction(async (tx) => toParticipant((await byManageToken(tx, token))[1]), { readOnly: true });

export const withdrawByToken = async (token: string): Promise<ParticipantView> => {
  const { view, uid, cohort, registrationId } = await db().runTransaction(async (tx) => {
    const [ref, data] = await byManageToken(tx, token);
    const quota = toQuota(await tx.get(quotaRef()));
    if (!TRANSITIONS[data.status].includes("withdrawn")) {
      throw new Problem(409, "Pendaftaran ini sudah tidak aktif. Kamu masih bisa menghapus datanya.");
    }
    const next = moveIn(tx, ref, data, quota, { to: "withdrawn", actor: "participant" }).data;
    return {
      view: toParticipant(next),
      uid: data.firebaseUid ?? null,
      cohort: data.cohort,
      registrationId: ref.id,
    };
  });
  if (uid) {
    await syncFinanceEntitlement({ uid, status: "revoked", cohort, registrationId });
  }
  return view;
};

export const eraseByToken = async (token: string): Promise<void> => {
  const info = await db().runTransaction(async (tx) => {
    const [ref, data] = await byManageToken(tx, token);
    eraseIn(tx, ref, data, toQuota(await tx.get(quotaRef())), "participant");
    return { uid: data.firebaseUid ?? null, cohort: data.cohort, registrationId: ref.id };
  });
  if (info.uid) {
    await syncFinanceEntitlement({
      uid: info.uid,
      status: "revoked",
      cohort: info.cohort,
      registrationId: info.registrationId,
    });
  }
};

// ---------------------------------------------------------------- Verifikasi

async function byVerifyToken(tx: Transaction, token: string): Promise<[DocumentReference, Stored]> {
  const found = await tx.get(registrations().where("verifyHash", "==", hashToken(token)).limit(1));
  const data = found.docs[0]?.data() as Stored | undefined;
  if (!data || (data.verifyExpiresAt?.toMillis() ?? 0) < Date.now()) {
    throw new Problem(410, "Tautan ini sudah dipakai atau sudah lewat masa berlakunya. Minta tautan baru, ya.");
  }
  return [found.docs[0].ref, data];
}

export const viewByVerifyToken = (token: string): Promise<ParticipantView> =>
  db().runTransaction(async (tx) => toParticipant((await byVerifyToken(tx, token))[1]), { readOnly: true });

/**
 * Yang memegang tautan ini berarti bisa membuka emailnya. Tautan kelola yang
 * lama ikut diganti, karena bisa saja dibuat orang lain yang mendaftarkan
 * email ini.
 */
export const confirmEmail = (token: string, manageToken: string): Promise<void> =>
  db().runTransaction(async (tx) => {
    const [ref, data] = await byVerifyToken(tx, token);
    tx.update(ref, {
      verifiedAt: Timestamp.now(),
      verifyHash: null,
      verifyExpiresAt: null,
      manageHash: hashToken(manageToken),
    });
    audit(tx, { actor: "participant", action: "verify", registration: ref.id, from: data.status, to: data.status, cohort: data.cohort });
  });

/** "Bukan aku yang mendaftar": datanya langsung dihapus. */
export const denyEmail = (token: string): Promise<void> =>
  db().runTransaction(async (tx) => {
    const [ref, data] = await byVerifyToken(tx, token);
    eraseIn(tx, ref, data, toQuota(await tx.get(quotaRef())), "participant");
  });

// ---------------------------------------------------- Redeem & Device Binding

export interface RedeemResult {
  registrationId: string;
  cohort: Cohort;
  status: "activated";
  activeDeviceId: string | null;
  entitlement: EntitlementSyncResult;
}

/**
 * Menukarkan kode undangan sekali pakai secara atomik dan mengikatnya ke UID
 * Firebase yang sudah diverifikasi server.
 */
export async function redeemInvitation(params: {
  inviteToken: string;
  idToken: string;
  deviceId?: string | null;
  researchConsent?: boolean;
}): Promise<RedeemResult> {
  const cleanDeviceId = params.deviceId?.trim() || null;
  if (cleanDeviceId && !DEVICE_ID_RE.test(cleanDeviceId)) {
    throw new Problem(400, "Penanda perangkat tidak valid.");
  }

  const user = await verifyFinanceUserToken(params.idToken);
  if (!user.emailVerified) {
    throw new Problem(403, "Verifikasi alamat email akunmu dulu sebelum mengaktifkan undangan beta.");
  }

  const userEmailKey = emailKey(user.email);
  const tokenHash = hashToken(params.inviteToken);

  const redeemed = await db().runTransaction(async (tx) => {
    const found = await tx.get(registrations().where("inviteHash", "==", tokenHash).limit(1));
    if (found.empty) {
      throw new Problem(410, "Kode undangan tidak valid atau sudah pernah dipakai.");
    }
    const ref = found.docs[0].ref;
    const data = found.docs[0].data() as Stored;
    const quota = toQuota(await tx.get(quotaRef()));

    const nowMs = Date.now();
    if (data.inviteRedeemedAt || data.status !== "invited" || !data.holdsSeat) {
      throw new Problem(410, "Undangan ini sudah dipakai atau tidak lagi aktif.");
    }
    if ((data.inviteExpiresAt?.toMillis() ?? 0) <= nowMs) {
      throw new Problem(410, "Kode undangan sudah melewati masa berlaku. Minta undangan baru ke admin.");
    }
    if (data.emailKey !== userEmailKey) {
      throw new Problem(403, "Undangan ini hanya berlaku untuk alamat email yang didaftarkan.");
    }
    if (usedSeats(quota) > Math.min(quota.total, maxSeats)) {
      throw new Problem(409, "Kuota peserta beta sudah penuh.");
    }

    const now = Timestamp.now();
    const cohort = data.cohort ?? "batch-1";
    tx.update(ref, {
      status: "activated",
      statusAt: now,
      inviteHash: null,
      inviteExpiresAt: null,
      inviteRedeemedAt: now,
      firebaseUid: user.uid,
      activeDeviceId: cleanDeviceId,
      deviceRegisteredAt: cleanDeviceId ? now : null,
      researchConsent: params.researchConsent ?? true,
      purgeAfter: purgeDate("activated", data.createdAt, now.toMillis()),
    });
    audit(tx, {
      actor: "participant",
      action: "redeem",
      registration: ref.id,
      from: "invited",
      to: "activated",
      cohort,
    });
    return { registrationId: ref.id, cohort };
  });

  const entitlement = await syncFinanceEntitlement({
    uid: user.uid,
    status: "active",
    cohort: redeemed.cohort,
    registrationId: redeemed.registrationId,
    activeDeviceId: cleanDeviceId,
    mintCustomToken: Boolean(cleanDeviceId),
  });

  return {
    registrationId: redeemed.registrationId,
    cohort: redeemed.cohort,
    status: "activated",
    activeDeviceId: cleanDeviceId,
    entitlement,
    ...(entitlement.customToken ? { customToken: entitlement.customToken } : {}),
  };
}

/**
 * Mendaftarkan atau mengganti perangkat aktif peserta beta secara sah.
 * Membutuhkan autentikasi ulang terbaru (<= 5 menit) agar perangkat lama tidak
 * dapat dibajak memakai sesi basi. Mengembalikan `customToken` segar untuk
 * perangkat baru karena refresh token sesi lama dicabut.
 */
export async function replaceActiveDevice(params: {
  idToken: string;
  deviceId: string;
}): Promise<{ activeDeviceId: string; entitlement: EntitlementSyncResult; customToken?: string }> {
  const cleanDeviceId = params.deviceId.trim();
  if (!DEVICE_ID_RE.test(cleanDeviceId)) {
    throw new Problem(400, "Penanda perangkat tidak valid.");
  }

  const user = await verifyFinanceUserToken(params.idToken);
  if (!user.emailVerified) {
    throw new Problem(403, "Email akun harus terverifikasi untuk mengganti perangkat.");
  }
  const ageSec = Math.floor(Date.now() / 1000) - user.authTime;
  if (ageSec > REAUTH_WINDOW_SEC) {
    throw new Problem(401, "Masuk ulang terlebih dahulu sebelum memindahkan perangkat aktif.");
  }

  await db().runTransaction(async (tx) => {
    const found = await tx.get(registrations().where("firebaseUid", "==", user.uid).limit(1));
    if (found.empty) {
      throw new Problem(403, "Akun ini belum terdaftar sebagai peserta beta aktif.");
    }
    const ref = found.docs[0].ref;
    const data = found.docs[0].data() as Stored;
    if (data.status !== "activated") {
      throw new Problem(403, "Status akses beta akun ini sedang tidak aktif.");
    }
    const now = Timestamp.now();
    tx.update(ref, {
      activeDeviceId: cleanDeviceId,
      deviceRegisteredAt: now,
    });
    audit(tx, {
      actor: "participant",
      action: "device_register",
      registration: ref.id,
      from: data.status,
      to: data.status,
      cohort: data.cohort,
    });
  });

  const entitlement = await syncFinanceActiveDevice({
    uid: user.uid,
    activeDeviceId: cleanDeviceId,
    mintCustomToken: true,
  });

  return {
    activeDeviceId: cleanDeviceId,
    entitlement,
    ...(entitlement.customToken ? { customToken: entitlement.customToken } : {}),
  };
}

/**
 * Menghapus akun dan seluruh data peserta dari server secara tuntas:
 * - seluruh `/users/{uid}/**` (termasuk `/users/{uid}/meta/summary`)
 * - dompet bersama & `/beta_access/{uid}`
 * - akun Firebase Auth
 * - data pendaftar Early Access yang tertaut (PII dihapus)
 * - rekaman telemetri pseudonim `researchUsers/{researchId}` bila dikirim
 *
 * Tetap dapat dijalankan oleh peserta yang akses betanya ditangguhkan atau
 * dicabut (membutuhkan autentikasi ulang <= 5 menit).
 */
export async function deleteSelfAccount(params: {
  idToken: string;
  researchId?: string | null;
}): Promise<{
  finance: FinancePurgeResult;
  erasedRegistration: boolean;
  deletedTelemetry: boolean;
}> {
  const user = await verifyFinanceUserToken(params.idToken);
  const ageSec = Math.floor(Date.now() / 1000) - user.authTime;
  if (ageSec > REAUTH_WINDOW_SEC) {
    throw new Problem(401, "Masuk ulang terlebih dahulu sebelum menghapus akun secara permanen.");
  }

  const deletedTelemetry = params.researchId
    ? await deleteResearchUserById(params.researchId)
    : false;
  const finance = await purgeFinanceAccountByUid(user.uid);
  let erasedRegistration = false;
  await db().runTransaction(async (tx) => {
    const byUid = await tx.get(registrations().where("firebaseUid", "==", user.uid).limit(1));
    const targetDoc = !byUid.empty
      ? byUid.docs[0]
      : user.emailVerified
        ? (await tx.get(registrations().where("emailKey", "==", emailKey(user.email)).limit(1))).docs[0]
        : undefined;
    if (!targetDoc) return;
    const data = targetDoc.data() as Stored;
    if (data.firebaseUid && data.firebaseUid !== user.uid) return;
    if (data.answers === null) {
      tx.update(targetDoc.ref, { firebaseUid: null });
      return;
    }
    const quotaSnap = await tx.get(quotaRef());
    eraseIn(tx, targetDoc.ref, { ...data, firebaseUid: null }, toQuota(quotaSnap), "participant");
    erasedRegistration = true;
  });

  return { finance, erasedRegistration, deletedTelemetry };
}

/**
 * Menyelesaikan permintaan hapus akun dari halaman web `/hapus-akun` oleh admin:
 * menghapus PII pendaftaran Early Access, data Finance (`/users/{uid}/**` &
 * `/beta_access/{uid}`), serta menandai permintaan sebagai `completed`.
 */
export async function completeWebDeletionRequest(
  requestId: string,
  actor: string,
  verifiedEmail: string
): Promise<{
  requestId: string;
  erasedRegistration: boolean;
  finance: FinancePurgeResult | null;
}> {
  if (!/^[A-Za-z0-9]{15,32}$/.test(requestId)) {
    throw new Problem(404, "Permintaan penghapusan tidak ditemukan.");
  }
  const reqRef = db().collection("deletionRequests").doc(requestId);
  const reqSnap = await reqRef.get();
  if (!reqSnap.exists) throw new Problem(404, "Permintaan penghapusan tidak ditemukan.");
  const reqData = reqSnap.data() as { emailHash?: string; status?: string };
  if (reqData.status === "completed") {
    throw new Problem(409, "Permintaan penghapusan ini sudah diselesaikan.");
  }

  const email = verifiedEmail.trim().toLowerCase();
  if (!email.includes("@") || !reqData.emailHash || emailKey(email) !== reqData.emailHash) {
    throw new Problem(409, "Alamat permintaan belum dapat diverifikasi.");
  }
  const found = await registrations().where("emailKey", "==", reqData.emailHash).limit(1).get();
  const target = found.docs[0];
  const data = target?.data() as Stored | undefined;
  // Pertahankan tautan sampai pembersihan selesai agar kegagalan bisa diulang.
  if (data && data.email !== email) {
    throw new Problem(409, "Alamat berbeda dari pendaftaran. Periksa kepemilikan akun.");
  }
  const linkedUid = data?.firebaseUid ?? await findFinanceUidByEmail(email);
  const finance = linkedUid ? await purgeFinanceAccountByUid(linkedUid) : null;
  let erasedRegistration = false;
  await db().runTransaction(async (tx) => {
    if (target) {
      const snap = await tx.get(target.ref);
      if (snap.exists) {
        const current = snap.data() as Stored;
        if (current.firebaseUid !== data?.firebaseUid) {
          throw new Problem(409, "Tautan akun berubah. Periksa ulang permintaan.");
        }
        const quotaSnap = await tx.get(quotaRef());
        eraseIn(tx, target.ref, { ...current, firebaseUid: null }, toQuota(quotaSnap), actor);
        erasedRegistration = true;
      }
    }
    tx.update(reqRef, {
      emailHash: FieldValue.delete(),
      emailHint: FieldValue.delete(),
      reason: FieldValue.delete(),
      status: "completed",
      completedAt: FieldValue.serverTimestamp(),
      completedBy: actor,
    });
  });
  await audits().add({
    actor,
    action: "erase",
    registration: null,
    from: null,
    to: null,
    cohort: null,
    at: FieldValue.serverTimestamp(),
  });

  return { requestId, erasedRegistration, finance };
}

// --------------------------------------------------------------------- Admin

interface Change {
  data: Stored;
  quota: Quota;
  inviteToken?: string;
}

/** Satu-satunya jalan perpindahan status. Kursi dan status berubah bersamaan. */
function moveIn(
  tx: Transaction,
  ref: DocumentReference,
  data: Stored,
  quota: Quota,
  { to, actor, cohort = data.cohort }: { to: Status; actor: string; cohort?: Cohort | null }
): Change {
  if (!TRANSITIONS[data.status].includes(to)) {
    throw new Problem(409, "Status itu tidak bisa dipilih dari status yang sekarang.");
  }
  if (data.holdsSeat && !SEATED.includes(data.status)) {
    throw new Problem(409, "Bebaskan dulu kursi lamanya setelah aksesnya dicabut.");
  }

  let nextQuota = quota;
  let holdsSeat = data.holdsSeat;
  if (to === "approved") {
    if (!cohort) throw new Problem(400, "Pilih batch dulu.");
    assertSeat(quota, cohort);
    nextQuota = withSeat(quota, cohort, 1);
    holdsSeat = true;
  }
  if (to === "invited" && !data.verifiedAt) {
    throw new Problem(409, "Emailnya belum terverifikasi. Kirim tautan verifikasi dulu.");
  }
  if (to === "activated" && (!holdsSeat || usedSeats(quota) > Math.min(quota.total, maxSeats))) {
    throw new Problem(409, "Tidak ada kursi untuk peserta ini.");
  }
  // Belum pernah diundang berarti belum ada akses yang harus dicabut.
  if (data.status === "approved" && !SEATED.includes(to) && data.cohort) {
    nextQuota = withSeat(quota, data.cohort, -1);
    holdsSeat = false;
  }

  const now = Timestamp.now();
  const isActive = SEATED.includes(to);
  let inviteToken: string | undefined;
  const extra: Partial<Stored> = {};

  if (to === "invited") {
    inviteToken = newToken();
    extra.inviteHash = hashToken(inviteToken);
    extra.inviteExpiresAt = inDays(now.toMillis(), INVITE_DAYS);
    extra.inviteRedeemedAt = null;
  } else if (!isActive || to === "suspended") {
    extra.inviteHash = null;
    extra.inviteExpiresAt = null;
  }

  const patch: Partial<Stored> = {
    status: to,
    cohort,
    holdsSeat,
    statusAt: now,
    purgeAfter: purgeDate(to, data.createdAt, now.toMillis()),
    ...(isActive ? {} : { verifyHash: null, verifyExpiresAt: null }),
    ...extra,
  };
  tx.update(ref, patch);
  if (nextQuota !== quota) writeQuota(tx, nextQuota);
  audit(tx, { actor, action: "status", registration: ref.id, from: data.status, to, cohort });
  return { data: { ...data, ...patch }, quota: nextQuota, inviteToken };
}

export type AdminAction =
  | { type: "status"; to: Status; from: Status; cohort?: Cohort }
  | { type: "cohort"; cohort: Cohort }
  | { type: "verification" }
  | { type: "invite" }
  | { type: "reset_device" }
  | { type: "release" }
  | { type: "erase" };

export interface AdminResult {
  registration: AdminRegistration | null;
  quota: Quota;
  verifyToken?: string;
  inviteToken?: string;
  entitlement?: EntitlementSyncResult;
}

export const administer = async (id: string, action: AdminAction, actor: string): Promise<AdminResult> => {
  let postSync:
    | { kind: "status"; uid: string; status: "active" | "suspended" | "revoked"; cohort: Cohort | null }
    | { kind: "device_reset"; uid: string }
    | null = null;

  const txResult = await db().runTransaction(async (tx) => {
    const ref = registrations().doc(id);
    const [snap, quotaSnap] = await tx.getAll(ref, quotaRef());
    const data = dataOf(snap);
    const quota = toQuota(quotaSnap);
    const result = (change: Partial<Stored>, nextQuota = quota): AdminResult => ({
      registration: toAdmin(id, { ...data, ...change }),
      quota: nextQuota,
    });

    switch (action.type) {
      case "status": {
        if (data.status !== action.from) {
          throw new Problem(409, "Statusnya sudah berubah. Muat ulang halaman ini dulu.");
        }
        const change = moveIn(tx, ref, data, quota, { to: action.to, actor, cohort: action.cohort });
        if (data.firebaseUid) {
          if (action.to === "suspended") {
            postSync = { kind: "status", uid: data.firebaseUid, status: "suspended", cohort: change.data.cohort };
          } else if (action.to === "revoked" || action.to === "withdrawn") {
            postSync = { kind: "status", uid: data.firebaseUid, status: "revoked", cohort: change.data.cohort };
          } else if (action.to === "activated") {
            postSync = { kind: "status", uid: data.firebaseUid, status: "active", cohort: change.data.cohort };
          }
        }
        return {
          ...result(change.data, change.quota),
          ...(change.inviteToken ? { inviteToken: change.inviteToken } : {}),
        };
      }

      case "cohort": {
        if (data.cohort === action.cohort) return result({});
        let nextQuota = quota;
        if (data.holdsSeat && data.cohort) {
          assertSeat(quota, action.cohort, true);
          nextQuota = withSeat(withSeat(quota, data.cohort, -1), action.cohort, 1);
          writeQuota(tx, nextQuota);
        }
        tx.update(ref, { cohort: action.cohort });
        audit(tx, { actor, action: "cohort", registration: id, from: data.status, to: data.status, cohort: action.cohort });
        if (data.firebaseUid && data.status === "activated") {
          postSync = { kind: "status", uid: data.firebaseUid, status: "active", cohort: action.cohort };
        }
        return result({ cohort: action.cohort }, nextQuota);
      }

      case "verification": {
        if (data.status !== "approved" || data.verifiedAt) {
          throw new Problem(409, "Tautan verifikasi hanya untuk peserta yang disetujui dan belum terverifikasi.");
        }
        const token = newToken();
        const patch = { verifyHash: hashToken(token), verifyExpiresAt: inDays(Date.now(), VERIFY_DAYS) };
        tx.update(ref, patch);
        audit(tx, { actor, action: "verification", registration: id, from: data.status, to: data.status, cohort: data.cohort });
        return { ...result(patch), verifyToken: token };
      }

      case "invite": {
        if (data.status !== "invited" || !data.verifiedAt || !data.holdsSeat) {
          throw new Problem(409, "Kode undangan baru hanya bisa dibuat untuk peserta berstatus Invited.");
        }
        const inviteToken = newToken();
        const patch = {
          inviteHash: hashToken(inviteToken),
          inviteExpiresAt: inDays(Date.now(), INVITE_DAYS),
          inviteRedeemedAt: null,
        };
        tx.update(ref, patch);
        audit(tx, { actor, action: "invite", registration: id, from: data.status, to: data.status, cohort: data.cohort });
        return { ...result(patch), inviteToken };
      }

      case "reset_device": {
        if (data.status !== "activated" || !data.firebaseUid) {
          throw new Problem(409, "Reset perangkat hanya untuk peserta aktif yang sudah terhubung ke akun.");
        }
        const patch = { activeDeviceId: null, deviceRegisteredAt: null };
        tx.update(ref, patch);
        audit(tx, { actor, action: "device_reset", registration: id, from: data.status, to: data.status, cohort: data.cohort });
        postSync = { kind: "device_reset", uid: data.firebaseUid };
        return result(patch);
      }

      case "release": {
        if (!data.holdsSeat || !data.cohort || SEATED.includes(data.status)) {
          throw new Problem(409, "Kursi hanya bisa dibebaskan setelah aksesnya dicabut.");
        }
        const nextQuota = withSeat(quota, data.cohort, -1);
        writeQuota(tx, nextQuota);
        audit(tx, { actor, action: "release", registration: id, from: data.status, to: data.status, cohort: data.cohort });
        if (data.answers === null) {
          tx.delete(ref);
          return { registration: null, quota: nextQuota };
        }
        tx.update(ref, { holdsSeat: false });
        return result({ holdsSeat: false }, nextQuota);
      }

      case "erase": {
        if (data.answers === null) throw new Problem(409, "Datanya sudah dihapus.");
        eraseIn(tx, ref, data, quota, actor);
        if (data.firebaseUid) {
          postSync = { kind: "status", uid: data.firebaseUid, status: "revoked", cohort: data.cohort };
        }
        const freesSeat = data.status === "approved" && data.cohort;
        return { registration: null, quota: freesSeat ? withSeat(quota, data.cohort!, -1) : quota };
      }
    }
  });

  if (postSync) {
    const syncOp = postSync as
      | { kind: "status"; uid: string; status: "active" | "suspended" | "revoked"; cohort: Cohort | null }
      | { kind: "device_reset"; uid: string };
    const entitlement =
      syncOp.kind === "device_reset"
        ? await syncFinanceActiveDevice({ uid: syncOp.uid, activeDeviceId: null })
        : await syncFinanceEntitlement({
            uid: syncOp.uid,
            status: syncOp.status,
            cohort: syncOp.cohort,
            registrationId: id,
            preserveDeviceId: syncOp.status === "active",
          });
    return { ...txResult, entitlement };
  }

  return txResult;
};

export const setQuota = (total: number, capacity: Quota["capacity"], actor: string): Promise<Quota> =>
  db().runTransaction(async (tx) => {
    const quota = toQuota(await tx.get(quotaRef()));
    if (total > maxSeats) throw new Problem(400, `Kuota paling banyak ${maxSeats} peserta.`);
    if (total < usedSeats(quota)) throw new Problem(409, `Sudah ada ${usedSeats(quota)} kursi yang terpakai.`);
    let planned = 0;
    for (const { value, label } of COHORTS) {
      if (capacity[value] < quota.used[value]) {
        throw new Problem(409, `${label} sudah berisi ${quota.used[value]} peserta.`);
      }
      planned += capacity[value];
    }
    if (planned > total) throw new Problem(400, "Jumlah semua batch melebihi kuota totalnya.");
    const next = { ...quota, total, capacity };
    writeQuota(tx, next);
    audit(tx, { actor, action: "quota", registration: null, from: null, to: null, cohort: null });
    return next;
  });

export async function overview(): Promise<{ registrations: AdminRegistration[]; quota: Quota; isCapped: boolean }> {
  const [list, quotaSnap] = await Promise.all([
    registrations().orderBy("createdAt", "desc").limit(LIST_LIMIT).get(),
    quotaRef().get(),
  ]);
  return {
    registrations: list.docs.map((d) => toAdmin(d.id, d.data() as Stored)),
    quota: toQuota(quotaSnap),
    isCapped: list.size === LIST_LIMIT,
  };
}

export async function history(id: string): Promise<AuditEntry[]> {
  const found = await audits().where("registration", "==", id).limit(100).get();
  return found.docs
    .map((d) => ({ ...(d.data() as Omit<AuditEntry, "id" | "at">), id: d.id, at: (d.get("at") as Timestamp).toMillis() }))
    .sort((a, b) => b.at - a.at);
}

// --------------------------------------------------------------- Masa simpan

/** Menghapus yang lewat masa simpan. Dijalankan tiap hari oleh penjadwal. */
export async function purgeExpired(): Promise<{
  registrations: number;
  counters: number;
  researchUsers: number;
  telemetryErrors: number;
}> {
  const now = Timestamp.now();
  const due = await registrations().where("purgeAfter", "<=", now).limit(200).get();
  let erased = 0;
  for (const { ref } of due.docs) {
    erased += await db().runTransaction(async (tx) => {
      const [snap, quotaSnap] = await tx.getAll(ref, quotaRef());
      const data = snap.data() as Stored | undefined;
      // Bisa saja statusnya baru diubah admin sesaat sebelum ini.
      if (!data?.purgeAfter || data.purgeAfter.toMillis() > now.toMillis()) return 0;
      eraseIn(tx, ref, data, toQuota(quotaSnap), "retention");
      return 1;
    });
  }

  const old = await db().collection("rateLimits").where("expiresAt", "<=", now).limit(400).get();
  if (!old.empty) {
    const batch = db().batch();
    old.docs.forEach((d) => batch.delete(d.ref));
    await batch.commit();
  }

  const telemetry = await purgeExpiredTelemetry(now);
  return {
    registrations: erased,
    counters: old.size,
    researchUsers: telemetry.researchUsers,
    telemetryErrors: telemetry.telemetryErrors,
  };
}
