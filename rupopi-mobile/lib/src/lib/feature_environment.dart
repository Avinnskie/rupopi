import '../data/user_profile_model.dart';

/// Daftar kapabilitas modular Rupopi yang terhubung ke environment flag dan
/// kebijakan paket (`SubscriptionTier.free` vs `SubscriptionTier.pro`).
///
/// Prinsip produk: fitur kebiasaan dasar (catat manual, saldo, dompet dasar,
/// budget bulanan, mode offline pribadi) **selalu gratis**. Paket Pro berfokus
/// pada automasi, kolaborasi skala lebih besar, analitik lintas-bulan, dan
/// pendamping keputusan finansial tingkat lanjut.
enum RupopiFeature {
  /// Mode offline penuh (kerja tanpa internet + sinkronisasi otomatis).
  offlineMode,

  /// Share Card sosmed interaktif bersama Rupi (Streak, Barang Tercapai,
  /// Rekap Pengeluaran & Mode Privasi) — Gratis Selamanya.
  socialShareCards,

  /// Wishlist ("Coba Dulu") yang terhubung ke Target Tabungan (Free: hingga 3
  /// wishlist aktif; Pro: tanpa batas + simulasi multi-skenario).
  wishlistToSavings,

  /// Split Bill bagi rata dasar (hingga 4 orang).
  splitBillBasic,

  /// Split Bill per item langsung dari AI Scan Struk + pajak/service/voucher.
  splitBillItemizedOcr,

  /// Baca notifikasi bank / e-wallet / QRIS untuk auto-catat (Android native
  /// 100% on-device dengan allowlist & filter anti-OTP) — Rupopi Pro.
  notificationAutoCapture,

  /// Kolaborasi dompet bersama multi-perangkat + Pantau Partner (opt-in) &
  /// segmen Pantau Uang Saku Anak untuk orang tua — Rupopi Pro.
  sharedWalletsExpanded,

  /// AI Scan Struk & Catat Suara tanpa batas kuota bulanan.
  unlimitedAiCapture,

  /// Analitik lintas-tahun, proyeksi cashflow, dan deteksi langganan berulang.
  deepInsightsAndForecast,

  /// Ekspor laporan otomatis Excel/CSV & template laporan pajak/bulanan.
  advancedExport,

  /// Simulasi "Coba Dulu" multi-skenario (cicilan, DP, efek ke Sisa Aman).
  multiScenarioTryFirst,

  /// Pengingat cerdas adaptif & widget layar utama kustom penuh.
  smartHabitAutomation,
}

/// Hasil evaluasi izin akses satu fitur pada environment & tier aktif.
class RupopiFeatureAccess {
  const RupopiFeatureAccess({
    required this.feature,
    required this.isAllowed,
    required this.isEnvironmentEnabled,
    required this.isProFeature,
    this.freeQuotaLimit,
    this.upgradePitch,
  });

  final RupopiFeature feature;
  final bool isAllowed;
  final bool isEnvironmentEnabled;
  final bool isProFeature;
  final int? freeQuotaLimit;
  final String? upgradePitch;
}

/// Konfigurasi environment & gerbang fitur Rupopi (siap dipakai di closed beta
/// maupun saat Rupopi Pro diluncurkan).
class RupopiFeatureEnvironment {
  const RupopiFeatureEnvironment({
    this.offlineModeEnabled = true,
    this.splitBillEnabled = true,
    this.closedBetaUnlockAll = true,
  });

  /// Konfigurasi bawaan dari compile-time `--dart-define` agar bisa dinyalakan
  /// atau dimatikan per build (dev / staging / prod) tanpa mengubah kode.
  factory RupopiFeatureEnvironment.fromBuildEnv() =>
      const RupopiFeatureEnvironment(
        offlineModeEnabled: bool.fromEnvironment(
          'RUPOPI_OFFLINE_MODE',
          defaultValue: true,
        ),
        splitBillEnabled: bool.fromEnvironment(
          'RUPOPI_SPLIT_BILL',
          defaultValue: true,
        ),
        closedBetaUnlockAll: bool.fromEnvironment(
          'RUPOPI_BETA_UNLOCK_ALL',
          defaultValue: true,
        ),
      );

  static final RupopiFeatureEnvironment current =
      RupopiFeatureEnvironment.fromBuildEnv();

  final bool offlineModeEnabled;
  final bool splitBillEnabled;

  /// Selama Closed Beta (20–30 peserta), seluruh fitur yang environment-nya
  /// aktif dibuka untuk riset adopsi tanpa paywall.
  final bool closedBetaUnlockAll;

  /// Batas kuota default untuk akun Gratis (saat paywall Pro diaktifkan).
  static const int freeMaxSharedWallets = 1;
  static const int proMaxSharedWallets = 5;
  static const int freeMaxSharedMembers = 3;
  static const int proMaxSharedMembers = 8;
  static const int freeMonthlyAiScans = 15;
  static const int freeMonthlySplitBills = 5;
  static const int freeMaxActiveWishlists = 3;

  RupopiFeatureAccess evaluate(
    RupopiFeature feature, {
    required SubscriptionTier tier,
  }) {
    final envEnabled = switch (feature) {
      RupopiFeature.offlineMode => offlineModeEnabled,
      RupopiFeature.splitBillBasic ||
      RupopiFeature.splitBillItemizedOcr => splitBillEnabled,
      _ => true,
    };

    final (isPro, freeLimit, pitch) = switch (feature) {
      RupopiFeature.offlineMode => (false, null, null),
      RupopiFeature.socialShareCards => (false, null, null),
      RupopiFeature.wishlistToSavings => (false, freeMaxActiveWishlists, null),
      RupopiFeature.splitBillBasic => (false, freeMonthlySplitBills, null),
      RupopiFeature.splitBillItemizedOcr => (
        true,
        freeMonthlySplitBills,
        'Pindai struk sekali lalu bagi per menu lengkap dengan pajak, service, dan voucher di Rupopi Pro.',
      ),
      RupopiFeature.notificationAutoCapture => (
        true,
        null,
        'Catat pengeluaran & pemasukan otomatis dari notifikasi bank dan e-wallet langsung di perangkat (Android) dengan Rupopi Pro.',
      ),
      RupopiFeature.sharedWalletsExpanded => (
        true,
        freeMaxSharedWallets,
        'Buat hingga $proMaxSharedWallets dompet bersama, pantau keuangan partner (opt-in), dan atur uang saku anak di Rupopi Pro.',
      ),
      RupopiFeature.unlimitedAiCapture => (
        true,
        freeMonthlyAiScans,
        'Catat lewat AI Scan Struk & Suara tanpa batas tiap bulan di Rupopi Pro.',
      ),
      RupopiFeature.deepInsightsAndForecast => (
        true,
        null,
        'Lihat tren lintas tahun, proyeksi arus kas sampai gajian berikutnya, dan radar langganan otomatis.',
      ),
      RupopiFeature.advancedExport => (
        true,
        null,
        'Ekspor laporan bulanan rapi ke Excel/CSV dengan ringkasan kategori dan dompet bersama.',
      ),
      RupopiFeature.multiScenarioTryFirst => (
        true,
        null,
        'Bandingkan skenario tunai vs cicilan dan dampaknya ke Sisa Aman sebelum checkout.',
      ),
      RupopiFeature.smartHabitAutomation => (
        true,
        null,
        'Aktifkan aturan pengingat adaptif, widget kustom penuh, dan auto-kategorisasi kebiasaan.',
      ),
    };

    final allowed =
        envEnabled && (!isPro || tier == SubscriptionTier.pro || closedBetaUnlockAll);

    return RupopiFeatureAccess(
      feature: feature,
      isAllowed: allowed,
      isEnvironmentEnabled: envEnabled,
      isProFeature: isPro,
      freeQuotaLimit: tier == SubscriptionTier.pro ? null : freeLimit,
      upgradePitch: pitch,
    );
  }
}
