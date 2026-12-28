/**
 * Pemberitahuan privasi untuk pendaftaran Early Access.
 *
 * Statusnya DRAF sampai disetujui pemilik Rupopi. Kalau isinya berubah, ganti
 * juga `version`. Pendaftaran otomatis tertutup lagi sampai versi baru itu
 * disetujui lewat EARLY_ACCESS_APPROVED_NOTICE.
 */
export const NOTICE = {
  version: "2026-12-28.1",
  updated: "28 Desember 2026",
} as const;

/** Masa simpan dalam hari. Dipakai teks pemberitahuan dan penghapusan di server. */
export const RETENTION = {
  /** Masih di daftar tunggu, sejak mendaftar. */
  waiting: 180,
  /** Tidak terpilih, mengundurkan diri, atau aksesnya dicabut. */
  closed: 30,
  /** Lama uji coba tiap peserta. */
  pilot: 14,
  /** Setelah uji cobanya selesai. */
  afterPilot: 60,
} as const;
