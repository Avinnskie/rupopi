import "server-only";

import { NOTICE } from "@/lib/early-access/notice";

/** Proyek Firebase yang menyimpan catatan keuangan pengguna. */
const FINANCE_PROJECT = "sakuflow-42219";

const env = (name: string): string => process.env[name]?.trim() ?? "";

export const isEmulator = Boolean(env("FIRESTORE_EMULATOR_HOST"));

// Emulator Auth menerima token tanpa tanda tangan. Kalau alamatnya sampai
// terpasang di server sungguhan, siapa pun bisa mengaku sebagai admin.
if (isEmulator !== Boolean(env("FIREBASE_AUTH_EMULATOR_HOST"))) {
  throw new Error("Emulator Firestore dan Auth harus dipakai bersamaan.");
}
if (isEmulator && env("VERCEL_ENV")) {
  throw new Error("Emulator tidak boleh dipakai di server yang di-deploy.");
}

export const projectId = isEmulator
  ? env("GCLOUD_PROJECT") || "demo-rupopi-early"
  : env("EARLY_ACCESS_PROJECT_ID");

// Data pendaftar tidak pernah boleh satu tempat dengan catatan keuangan.
if (projectId === FINANCE_PROJECT) {
  throw new Error("Early Access harus memakai proyek Firebase terpisah dari data keuangan.");
}

export function parsePrivateKey(raw: string): string {
  const trimmed = raw.trim();
  const unquoted =
    (trimmed.startsWith('"') && trimmed.endsWith('"')) ||
    (trimmed.startsWith("'") && trimmed.endsWith("'"))
      ? trimmed.slice(1, -1)
      : trimmed;
  return unquoted.replace(/\\r\\n/g, "\n").replace(/\\n/g, "\n").replace(/\r\n/g, "\n");
}

export const credentials = {
  clientEmail: env("EARLY_ACCESS_CLIENT_EMAIL"),
  privateKey: parsePrivateKey(env("EARLY_ACCESS_PRIVATE_KEY")),
};

export const operator = env("EARLY_ACCESS_OPERATOR");
export const contact = env("EARLY_ACCESS_CONTACT");

/** Kunci untuk mengacak email dan alamat IP sebelum dipakai sebagai penanda. */
export const pepper = isEmulator
  ? env("EARLY_ACCESS_PEPPER") || "hanya-untuk-emulator-bukan-rahasia-000"
  : env("EARLY_ACCESS_PEPPER");

const seats = Number(env("EARLY_ACCESS_MAX_SEATS") || 30);
/** Batas atas kuota. Admin bisa menurunkannya, tetapi tidak melewatinya. */
export const maxSeats = Number.isInteger(seats) && seats > 0 ? seats : 30;

export const isStorageReady =
  isEmulator || Boolean(projectId && credentials.clientEmail && credentials.privateKey && pepper.length >= 32);

/** Yang masih kurang sebelum pendaftaran sungguhan boleh dibuka. */
export function missingForOpening(): string[] {
  const missing: string[] = [];
  if (!isStorageReady) missing.push("penyimpanan");
  if (!operator || !contact) missing.push("nama dan kontak penanggung jawab");
  if (env("EARLY_ACCESS_APPROVED_NOTICE") !== NOTICE.version) missing.push("persetujuan pemberitahuan privasi");
  if (env("EARLY_ACCESS_REGISTRATION") !== "open") missing.push("izin membuka pendaftaran");
  return missing;
}

export type RegistrationMode = "open" | "trial" | "closed";

/**
 * Tertutup secara bawaan. "trial" hanya untuk emulator dan preview, dan
 * formulirnya diberi tanda percobaan.
 */
export function registrationMode(): RegistrationMode {
  if (isEmulator) return env("EARLY_ACCESS_REGISTRATION") === "closed" ? "closed" : "trial";
  if (env("EARLY_ACCESS_REGISTRATION") === "trial" && env("VERCEL_ENV") === "preview" && isStorageReady) {
    return "trial";
  }
  return missingForOpening().length === 0 ? "open" : "closed";
}

const TRIAL_ADMIN = "admin@contoh.test";

/** Akun Google yang boleh membuka Control Center. Kosong berarti tidak ada. */
export const admins: readonly string[] = (env("EARLY_ACCESS_ADMINS") || (isEmulator ? TRIAL_ADMIN : ""))
  .split(",")
  .map((email) => email.trim().toLowerCase())
  .filter(Boolean);

/** Konfigurasi web untuk tombol masuk admin. Bukan rahasia, tetapi hanya dikirim ke halaman itu. */
export const webConfig = {
  projectId,
  apiKey: isEmulator ? "emulator" : env("EARLY_ACCESS_WEB_API_KEY"),
  authDomain: env("EARLY_ACCESS_AUTH_DOMAIN") || `${projectId}.firebaseapp.com`,
  emulator: isEmulator ? { url: `http://${env("FIREBASE_AUTH_EMULATOR_HOST")}`, email: admins[0] } : null,
};
export type WebConfig = typeof webConfig;

export const cronSecret = env("CRON_SECRET");
