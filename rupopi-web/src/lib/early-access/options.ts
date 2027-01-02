/**
 * Semua pilihan di formulir Early Access. Jawabannya hanya boleh salah satu
 * dari kode di sini, jadi tidak ada kolom bebas tempat orang bisa menulis saldo
 * atau rekeningnya.
 */
export interface Choice<T extends string = string> {
  value: T;
  label: string;
  hint?: string;
}

export const PLATFORMS = [
  { value: "android", label: "Android" },
  { value: "iphone", label: "iPhone" },
] as const satisfies readonly Choice[];

export const METHODS = [
  { value: "none", label: "Jarang atau tidak mencatat" },
  { value: "spreadsheet", label: "Excel atau Google Sheets" },
  { value: "bank", label: "Lihat mutasi bank, e-wallet, atau QRIS" },
  { value: "app", label: "Aplikasi pencatat lain" },
  { value: "notes", label: "Catatan di HP atau buku" },
  { value: "other", label: "Cara lain" },
] as const satisfies readonly Choice[];

export const FREQUENCIES = [
  { value: "0", label: "Tidak pernah" },
  { value: "1-2", label: "1–2 hari" },
  { value: "3-4", label: "3–4 hari" },
  { value: "5-7", label: "5–7 hari" },
  { value: "unsure", label: "Tidak yakin" },
] as const satisfies readonly Choice[];

export const OBSTACLES = [
  { value: "forget", label: "Sering lupa mencatat" },
  { value: "effort", label: "Terlalu banyak yang harus diketik" },
  { value: "recap", label: "Sulit melihat rekapnya" },
  { value: "value", label: "Belum terasa manfaatnya" },
  { value: "privacy", label: "Khawatir soal privasi" },
  { value: "enough", label: "Cara yang sekarang sudah cukup" },
  { value: "other", label: "Hal lain" },
] as const satisfies readonly Choice[];
export const MAX_OBSTACLES = 2;

export const FEATURES = [
  { value: "receipt", label: "Scan struk" },
  { value: "voice", label: "Catat pakai suara" },
  { value: "manual", label: "Catat manual" },
  { value: "safe", label: "Sisa Aman", hint: "Uang yang aman dipakai sampai gajian" },
  { value: "try", label: "Coba Dulu", hint: "Tanya Rupi sebelum membeli" },
  { value: "plan", label: "Budget dan tabungan" },
  { value: "insight", label: "Insight pengeluaran" },
] as const satisfies readonly Choice[];
export const MAX_FEATURES = 3;

export const COMMITMENTS = [
  { value: "yes", label: "Bersedia" },
  { value: "unsure", label: "Belum yakin" },
  { value: "no", label: "Tidak bisa" },
] as const satisfies readonly Choice[];

export const INTERVIEWS = [
  { value: "yes", label: "Boleh" },
  { value: "no", label: "Tidak dulu" },
] as const satisfies readonly Choice[];

type Value<T extends readonly Choice[]> = T[number]["value"];
export type Platform = Value<typeof PLATFORMS>;
export type Method = Value<typeof METHODS>;
export type Frequency = Value<typeof FREQUENCIES>;
export type Obstacle = Value<typeof OBSTACLES>;
export type Feature = Value<typeof FEATURES>;
export type Commitment = Value<typeof COMMITMENTS>;
export type Interview = Value<typeof INTERVIEWS>;

export const labelOf = (choices: readonly Choice[], value: string): string =>
  choices.find((c) => c.value === value)?.label ?? value;

// ------------------------------------------------------------------- Status

export const STATUSES = [
  { value: "pending_review", label: "Pending Review" },
  { value: "waitlisted", label: "Waitlisted" },
  { value: "approved", label: "Approved" },
  { value: "invited", label: "Invited" },
  { value: "activated", label: "Activated" },
  { value: "suspended", label: "Suspended" },
  { value: "rejected", label: "Rejected" },
  { value: "revoked", label: "Revoked" },
  { value: "withdrawn", label: "Withdrawn" },
] as const satisfies readonly Choice[];
export type Status = Value<typeof STATUSES>;

/** Status yang memakai kursi peserta. Suspended tetap menahan kursi agar bisa dipulihkan. */
export const SEATED: readonly Status[] = ["approved", "invited", "activated", "suspended"];

/** Perpindahan status yang boleh dilakukan admin. Yang lain ditolak server. */
export const TRANSITIONS: Record<Status, readonly Status[]> = {
  pending_review: ["approved", "waitlisted", "rejected", "withdrawn"],
  waitlisted: ["approved", "rejected", "withdrawn"],
  approved: ["invited", "waitlisted", "withdrawn"],
  invited: ["activated", "suspended", "revoked", "withdrawn"],
  activated: ["suspended", "revoked", "withdrawn"],
  suspended: ["activated", "revoked", "withdrawn"],
  rejected: ["waitlisted"],
  revoked: ["waitlisted"],
  withdrawn: [],
};

export const COHORTS = [
  { value: "batch-1", label: "Batch 1" },
  { value: "batch-2", label: "Batch 2" },
] as const satisfies readonly Choice[];
export type Cohort = Value<typeof COHORTS>;

/** Usulan awal: 10 orang dulu, sisanya setelah batch pertama stabil. */
export const DEFAULT_CAPACITY = { total: 30, "batch-1": 10, "batch-2": 20 } as const;
