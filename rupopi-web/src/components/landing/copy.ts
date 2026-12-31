/** Angka contoh untuk seluruh landing page. Saling cocok dari satu bagian ke bagian lain. */
export const SAMPLE = {
  balance: 4_250_000,
  daysToPayday: 12,
  deductions: [
    { key: "titipan", label: "Titipan teman", amount: 180_000, img: "feat_titipan", from: "left" },
    { key: "tagihan", label: "Kos dan listrik", amount: 1_200_000, img: "feat_tagihan", from: "right" },
    { key: "budget", label: "Jatah makan bulan ini", amount: 850_000, img: "feat_budget", from: "left" },
  ],
} as const;

export const SAFE_TO_SPEND =
  SAMPLE.balance - SAMPLE.deductions.reduce((sum, d) => sum + d.amount, 0);

export const RECEIPT_ITEMS = [
  { name: "Beras 5 kg", price: 74_500, group: "belanja" },
  { name: "Telur 1 kg", price: 29_000, group: "belanja" },
  { name: "Kopi susu 2x", price: 36_000, group: "makan" },
  { name: "Roti tawar", price: 18_500, group: "makan" },
  { name: "Tiket nonton", price: 50_000, group: "hiburan" },
] as const;

export const RECEIPT_GROUPS = [
  { key: "belanja", label: "Belanja harian", img: "cat_belanja", tint: "bg-tint-sky" },
  { key: "makan", label: "Makan dan minum", img: "cat_makan", tint: "bg-tint-peach" },
  { key: "hiburan", label: "Hiburan", img: "cat_hiburan", tint: "bg-tint-lavender" },
] as const;

export const TEAM = [
  { img: "feat_pindai_struk", tint: "bg-tint-peach", name: "Scan struk", body: "Foto struknya, isinya tercatat per barang." },
  { img: "feat_tagihan", tint: "bg-tint-sky", name: "Tagihan", body: "Kos, listrik, cicilan, lengkap dengan jatuh temponya." },
  { img: "feat_nabung", tint: "bg-tint-lemon", name: "Nabung", body: "Pasang target, Rupi sarankan setoran bulanannya." },
  { img: "feat_budget", tint: "bg-tint-peach", name: "Budget", body: "Batas per kategori, diingatkan sebelum lewat." },
  { img: "feat_titipan", tint: "bg-tint-mint", name: "Uang titipan", body: "Uang teman dipisah, tidak ikut terpakai." },
  { img: "feat_susun_ulang", tint: "bg-tint-sky", name: "Susun ulang", body: "Gajian mundur? Geser rencananya, lihat hasilnya." },
  { img: "feat_insight", tint: "bg-tint-mint", name: "Insight", body: "Tahu uangmu paling banyak lari ke mana." },
  { img: "feat_pengingat", tint: "bg-tint-lavender", name: "Pengingat", body: "Colekan kecil sebelum jatuh tempo." },
] as const;

export const TRY_PRESETS = [
  { label: "Kopi susu", price: 28_000 },
  { label: "Sepatu lari", price: 750_000 },
  { label: "HP baru", price: 3_900_000 },
] as const;

export function rupiah(value: number): string {
  const abs = Math.abs(Math.round(value));
  return `Rp ${String(abs).replace(/\B(?=(\d{3})+(?!\d))/g, ".")}`;
}
