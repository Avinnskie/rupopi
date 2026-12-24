/**
 * Tautan download aplikasi. Cukup diisi di sini, semua tombol ikut.
 * Isi dengan alamat lengkap (Google Play, App Store, atau file APK).
 * - string kosong: platformnya tampil sebagai "segera hadir"
 * - null: platformnya tidak ditampilkan
 */
export const DOWNLOAD: { android: string | null; ios: string | null } = {
  android: "",
  ios: "",
};

export const PLATFORMS = [
  { key: "android", name: "Android" },
  { key: "ios", name: "iPhone" },
] as const;

/** Tautan untuk perangkat pengunjung. Di komputer hasilnya null. */
export function linkForThisDevice(): string | null {
  const ua = window.navigator.userAgent;
  if (/android/i.test(ua)) return DOWNLOAD.android || null;
  if (/iphone|ipad|ipod/i.test(ua)) return DOWNLOAD.ios || null;
  return null;
}
