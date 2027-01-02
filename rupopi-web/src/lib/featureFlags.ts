export type FeatureFlagMode = "off" | "betaOnly" | "proOnly" | "freeForAll";

export const FEATURE_FLAG_MODES: readonly { value: FeatureFlagMode; label: string }[] = [
  { value: "off", label: "Mati" },
  { value: "betaOnly", label: "Beta" },
  { value: "proOnly", label: "Pro" },
  { value: "freeForAll", label: "Gratis" },
];

export type RupopiFeatureKey =
  | "offlineMode"
  | "socialShareCards"
  | "wishlistToSavings"
  | "splitBillBasic"
  | "splitBillItemizedOcr"
  | "notificationAutoCapture"
  | "sharedWalletsExpanded"
  | "unlimitedAiCapture"
  | "deepInsightsAndForecast"
  | "advancedExport"
  | "multiScenarioTryFirst"
  | "smartHabitAutomation";

export interface FeatureFlagDescriptor {
  key: RupopiFeatureKey;
  title: string;
  subtitle: string;
  category: "Inti & Gratis" | "Premium / Rupopi Pro";
  defaultMode: FeatureFlagMode;
}

/**
 * Katalog canonical Feature Flag Rupopi — harus 1:1 dengan enum `RupopiFeature`
 * pada `rupopi-mobile/lib/src/lib/feature_environment.dart`.
 */
export const FEATURE_FLAG_CATALOG: readonly FeatureFlagDescriptor[] = [
  {
    key: "offlineMode",
    title: "Mode Offline Penuh",
    subtitle: "Catat tanpa internet, sinkron otomatis saat online.",
    category: "Inti & Gratis",
    defaultMode: "freeForAll",
  },
  {
    key: "socialShareCards",
    title: "Kartu Bagikan Progres Rupi",
    subtitle: "Share streak, target tabungan, & rekap dengan mode privasi.",
    category: "Inti & Gratis",
    defaultMode: "freeForAll",
  },
  {
    key: "wishlistToSavings",
    title: "Wishlist ↔ Target Tabungan",
    subtitle: "Hubungkan Coba Dulu ke target nabung (Gratis s.d. 3, Pro tanpa batas).",
    category: "Inti & Gratis",
    defaultMode: "freeForAll",
  },
  {
    key: "splitBillBasic",
    title: "Split Bill Bagi Rata",
    subtitle: "Hitung patungan teman eksak tanpa selisih Rp 1 & lacak pelunasan.",
    category: "Inti & Gratis",
    defaultMode: "freeForAll",
  },
  {
    key: "splitBillItemizedOcr",
    title: "Split Bill Per Menu & Struk",
    subtitle: "Bagi per menu lengkap pajak, service, dan diskon proporsional.",
    category: "Premium / Rupopi Pro",
    defaultMode: "proOnly",
  },
  {
    key: "notificationAutoCapture",
    title: "Auto-Catat Notifikasi Bank",
    subtitle: "Baca notif bank/e-wallet 100% di HP Android dengan filter anti-OTP.",
    category: "Premium / Rupopi Pro",
    defaultMode: "proOnly",
  },
  {
    key: "sharedWalletsExpanded",
    title: "Pantau Partner & Uang Saku Anak",
    subtitle: "Mode kolaborasi Partner opt-in & batas uang saku mingguan anak.",
    category: "Premium / Rupopi Pro",
    defaultMode: "proOnly",
  },
  {
    key: "unlimitedAiCapture",
    title: "AI Scan & Suara Tanpa Batas",
    subtitle: "Scan struk & catat suara melampaui kuota bulanan gratis.",
    category: "Premium / Rupopi Pro",
    defaultMode: "proOnly",
  },
  {
    key: "deepInsightsAndForecast",
    title: "Analitik & Proyeksi Arus Kas",
    subtitle: "Tren lintas bulan & radar pengeluaran berulang otomatis.",
    category: "Premium / Rupopi Pro",
    defaultMode: "proOnly",
  },
  {
    key: "advancedExport",
    title: "Ekspor Laporan Excel/CSV",
    subtitle: "Unduh rekap rapi CSV/Excel untuk arsip bulanan.",
    category: "Premium / Rupopi Pro",
    defaultMode: "proOnly",
  },
  {
    key: "multiScenarioTryFirst",
    title: "Coba Dulu Multi-Skenario",
    subtitle: "Bandingkan tunai vs cicilan terhadap Sisa Aman sebelum checkout.",
    category: "Premium / Rupopi Pro",
    defaultMode: "proOnly",
  },
  {
    key: "smartHabitAutomation",
    title: "Automasi Kebiasaan & Widget",
    subtitle: "Pengingat cerdas & kustomisasi penuh widget Rupi.",
    category: "Premium / Rupopi Pro",
    defaultMode: "proOnly",
  },
];

export type FeatureFlagMap = Record<RupopiFeatureKey, FeatureFlagMode>;

export interface FeatureFlagConfig {
  closedBetaUnlockAll: boolean;
  flags: FeatureFlagMap;
  updatedAt: string | null;
  updatedBy: string | null;
}

export function defaultFeatureFlags(): FeatureFlagMap {
  return Object.fromEntries(
    FEATURE_FLAG_CATALOG.map((item) => [item.key, item.defaultMode])
  ) as FeatureFlagMap;
}

export function defaultFeatureFlagConfig(): FeatureFlagConfig {
  return {
    closedBetaUnlockAll: true,
    flags: defaultFeatureFlags(),
    updatedAt: null,
    updatedBy: null,
  };
}

export const VALID_FLAG_MODES = new Set<string>(FEATURE_FLAG_MODES.map((m) => m.value));
export const VALID_FEATURE_KEYS = new Set<string>(FEATURE_FLAG_CATALOG.map((item) => item.key));
