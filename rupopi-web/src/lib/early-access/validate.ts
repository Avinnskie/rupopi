import {
  COMMITMENTS,
  FEATURES,
  FREQUENCIES,
  INTERVIEWS,
  MAX_FEATURES,
  MAX_OBSTACLES,
  METHODS,
  OBSTACLES,
  PLATFORMS,
  type Choice,
  type Commitment,
  type Feature,
  type Frequency,
  type Interview,
  type Method,
  type Obstacle,
  type Platform,
} from "./options";

export interface Registration {
  adult: true;
  platform: Platform;
  method: Method;
  frequency: Frequency;
  obstacles: Obstacle[];
  features: Feature[];
  commitment: Commitment;
  interview: Interview | null;
  nickname: string;
  email: string;
  noticeVersion: string;
}

export type FieldErrors = Partial<Record<keyof Registration, string>>;

export const MAX_NICKNAME = 40;
const MAX_EMAIL = 254;
const EMAIL = /^[^\s@<>()[\],;:\\"]+@[a-z0-9](?:[a-z0-9-]*[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]*[a-z0-9])?)+$/i;

const FIELDS: readonly (keyof Registration)[] = [
  "adult",
  "platform",
  "method",
  "frequency",
  "obstacles",
  "features",
  "commitment",
  "interview",
  "nickname",
  "email",
  "noticeVersion",
];

const isOne = (choices: readonly Choice[], value: unknown): boolean =>
  typeof value === "string" && choices.some((c) => c.value === value);

const isSome = (choices: readonly Choice[], value: unknown, max: number): value is string[] =>
  Array.isArray(value) &&
  value.length >= 1 &&
  value.length <= max &&
  new Set(value).size === value.length &&
  value.every((v) => isOne(choices, v));

export const cleanEmail = (value: string): string => value.trim().toLowerCase();

export function emailError(value: unknown): string | null {
  if (typeof value !== "string" || !value.trim()) return "Isi email untuk menerima undangan.";
  const email = cleanEmail(value);
  if (email.length > MAX_EMAIL || email.includes("..") || !EMAIL.test(email)) {
    return "Alamat emailnya belum lengkap. Contoh: nama@gmail.com";
  }
  return null;
}

export function nicknameError(value: unknown): string | null {
  if (value === undefined || value === null || value === "") return null;
  if (typeof value !== "string") return "Nama panggilan belum sesuai.";
  if (value.trim().length > MAX_NICKNAME) return `Paling panjang ${MAX_NICKNAME} huruf.`;
  if (/[\u0000-\u001f\u007f<>]/.test(value)) return "Ada karakter yang tidak bisa dipakai.";
  // Nama panggilan tidak butuh angka panjang, tetapi nomor rekening dan HP iya.
  if (/\d{5,}/.test(value.replace(/[\s.-]/g, ""))) return "Cukup nama panggilan, tanpa nomor.";
  return null;
}

/**
 * Dipakai di form dan sekali lagi di server. Kolom yang tidak dikenal ditolak,
 * supaya data keuangan tidak bisa ikut terkirim walau lewat jalan lain.
 */
export function validateRegistration(
  input: unknown,
  noticeVersion: string
): { ok: true; value: Registration } | { ok: false; errors: FieldErrors; unknown: string[] } {
  const data = (typeof input === "object" && input !== null && !Array.isArray(input) ? input : {}) as Record<
    string,
    unknown
  >;
  const unknown = Object.keys(data).filter((key) => !FIELDS.includes(key as keyof Registration));
  const errors: FieldErrors = {};

  if (data.adult !== true) errors.adult = "Uji coba ini hanya untuk yang berusia 18 tahun ke atas.";
  if (!isOne(PLATFORMS, data.platform)) errors.platform = "Pilih HP yang kamu pakai.";
  if (!isOne(METHODS, data.method)) errors.method = "Pilih cara yang paling sering kamu pakai.";
  if (!isOne(FREQUENCIES, data.frequency)) errors.frequency = "Pilih yang paling mendekati.";
  if (!isSome(OBSTACLES, data.obstacles, MAX_OBSTACLES)) {
    errors.obstacles = `Pilih 1 atau ${MAX_OBSTACLES} hambatan.`;
  }
  if (!isSome(FEATURES, data.features, MAX_FEATURES)) {
    errors.features = `Pilih 1 sampai ${MAX_FEATURES} fitur.`;
  }
  if (!isOne(COMMITMENTS, data.commitment)) errors.commitment = "Pilih salah satu.";
  if (data.interview !== null && data.interview !== undefined && !isOne(INTERVIEWS, data.interview)) {
    errors.interview = "Pilih salah satu, atau kosongkan.";
  }
  const nickname = nicknameError(data.nickname);
  if (nickname) errors.nickname = nickname;
  const email = emailError(data.email);
  if (email) errors.email = email;
  if (data.noticeVersion !== noticeVersion) {
    errors.noticeVersion = "Baca dan setujui pemberitahuan privasinya dulu.";
  }

  if (Object.keys(errors).length > 0 || unknown.length > 0) return { ok: false, errors, unknown };
  return {
    ok: true,
    value: {
      adult: true,
      platform: data.platform as Platform,
      method: data.method as Method,
      frequency: data.frequency as Frequency,
      obstacles: data.obstacles as Obstacle[],
      features: data.features as Feature[],
      commitment: data.commitment as Commitment,
      interview: (data.interview as Interview | null | undefined) ?? null,
      nickname: typeof data.nickname === "string" ? data.nickname.trim() : "",
      email: cleanEmail(data.email as string),
      noticeVersion,
    },
  };
}
