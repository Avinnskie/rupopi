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
import { db } from "./firebase";
import { Problem } from "./problem";

const DAY = 86_400_000;
const VERIFY_DAYS = 7;
const LIST_LIMIT = 1000;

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
    isLinkPending: data.verifyHash !== null && (data.verifyExpiresAt?.toMillis() ?? 0) > Date.now(),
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

export const withdrawByToken = (token: string): Promise<ParticipantView> =>
  db().runTransaction(async (tx) => {
    const [ref, data] = await byManageToken(tx, token);
    const quota = toQuota(await tx.get(quotaRef()));
    if (!TRANSITIONS[data.status].includes("withdrawn")) {
      throw new Problem(409, "Pendaftaran ini sudah tidak aktif. Kamu masih bisa menghapus datanya.");
    }
    return toParticipant(moveIn(tx, ref, data, quota, { to: "withdrawn", actor: "participant" }).data);
  });

export const eraseByToken = (token: string): Promise<void> =>
  db().runTransaction(async (tx) => {
    const [ref, data] = await byManageToken(tx, token);
    eraseIn(tx, ref, data, toQuota(await tx.get(quotaRef())), "participant");
  });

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

// --------------------------------------------------------------------- Admin

interface Change {
  data: Stored;
  quota: Quota;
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
  const patch = {
    status: to,
    cohort,
    holdsSeat,
    statusAt: now,
    purgeAfter: purgeDate(to, data.createdAt, now.toMillis()),
    ...(isActive ? {} : { verifyHash: null, verifyExpiresAt: null }),
  };
  tx.update(ref, patch);
  if (nextQuota !== quota) writeQuota(tx, nextQuota);
  audit(tx, { actor, action: "status", registration: ref.id, from: data.status, to, cohort });
  return { data: { ...data, ...patch }, quota: nextQuota };
}

export type AdminAction =
  | { type: "status"; to: Status; from: Status; cohort?: Cohort }
  | { type: "cohort"; cohort: Cohort }
  | { type: "verification" }
  | { type: "release" }
  | { type: "erase" };

export interface AdminResult {
  registration: AdminRegistration | null;
  quota: Quota;
  verifyToken?: string;
}

export const administer = (id: string, action: AdminAction, actor: string): Promise<AdminResult> =>
  db().runTransaction(async (tx) => {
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
        return result(change.data, change.quota);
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
        const freesSeat = data.status === "approved" && data.cohort;
        return { registration: null, quota: freesSeat ? withSeat(quota, data.cohort!, -1) : quota };
      }
    }
  });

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
export async function purgeExpired(): Promise<{ registrations: number; counters: number }> {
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
  return { registrations: erased, counters: old.size };
}
