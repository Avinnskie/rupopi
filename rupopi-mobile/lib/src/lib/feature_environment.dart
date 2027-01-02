import '../data/user_profile_model.dart';

/// Mode aktivasi per fitur agar mudah diganti antara pengujian Closed Beta
/// dan peluncuran publik Rupopi Pro tanpa mengubah kode fitur.
enum FeatureFlagMode {
  /// Fitur disembunyikan / nonaktif sepenuhnya.
  off,

  /// Terbuka saat Closed Beta (`closedBetaUnlockAll == true`) atau akun Pro.
  betaOnly,

  /// Fitur premium Rupopi Pro (terbuka saat `closedBetaUnlockAll == true` atau
  /// akun `SubscriptionTier.pro`, terkunci di akun Gratis pasca-beta).
  proOnly,

  /// Terbuka gratis untuk semua pengguna.
  freeForAll,
}

extension FeatureFlagModeX on FeatureFlagMode {
  String get code => name;

  String get label => switch (this) {
    FeatureFlagMode.off => 'Mati',
    FeatureFlagMode.betaOnly => 'Beta',
    FeatureFlagMode.proOnly => 'Pro',
    FeatureFlagMode.freeForAll => 'Gratis',
  };

  static FeatureFlagMode? fromCode(String? code) => switch (code) {
    'off' => FeatureFlagMode.off,
    'betaOnly' => FeatureFlagMode.betaOnly,
    'proOnly' => FeatureFlagMode.proOnly,
    'freeForAll' => FeatureFlagMode.freeForAll,
    _ => null,
  };
}

/// Daftar kapabilitas modular Rupopi yang terhubung ke feature flag dan
/// kebijakan paket (`SubscriptionTier.free` vs `SubscriptionTier.pro`).
///
/// Prinsip produk: fitur kebiasaan dasar (catat manual, saldo, dompet dasar,
/// budget bulanan, share card sosmed, mode offline pribadi) **selalu gratis**.
/// Paket Pro berfokus pada automasi, kolaborasi keluarga/partner, analitik
/// lintas-bulan, dan pendamping keputusan finansial tingkat lanjut.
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

extension RupopiFeatureX on RupopiFeature {
  String get title => switch (this) {
    RupopiFeature.offlineMode => 'Mode Offline Penuh',
    RupopiFeature.socialShareCards => 'Kartu Bagikan Progres Rupi',
    RupopiFeature.wishlistToSavings => 'Wishlist ↔ Target Tabungan',
    RupopiFeature.splitBillBasic => 'Split Bill Bagi Rata',
    RupopiFeature.splitBillItemizedOcr => 'Split Bill Per Menu & Struk',
    RupopiFeature.notificationAutoCapture => 'Auto-Catat Notifikasi Bank',
    RupopiFeature.sharedWalletsExpanded => 'Pantau Partner & Uang Saku Anak',
    RupopiFeature.unlimitedAiCapture => 'AI Scan & Suara Tanpa Batas',
    RupopiFeature.deepInsightsAndForecast => 'Analitik & Proyeksi Arus Kas',
    RupopiFeature.advancedExport => 'Ekspor Laporan Excel/CSV',
    RupopiFeature.multiScenarioTryFirst => 'Coba Dulu Multi-Skenario',
    RupopiFeature.smartHabitAutomation => 'Automasi Kebiasaan & Widget',
  };

  String get subtitle => switch (this) {
    RupopiFeature.offlineMode =>
      'Catat tanpa internet, sinkron otomatis saat online.',
    RupopiFeature.socialShareCards =>
      'Share streak, target tabungan, & rekap dengan privasi.',
    RupopiFeature.wishlistToSavings =>
      'Gratis hingga 3 wishlist aktif, Pro tanpa batas.',
    RupopiFeature.splitBillBasic => 'Bagi rata patungan teman & lacak pelunasan.',
    RupopiFeature.splitBillItemizedOcr =>
      'Bagi per menu lengkap pajak, service, dan diskon proporsional.',
    RupopiFeature.notificationAutoCapture =>
      'Baca notif bank/e-wallet 100% di HP Android (anti-OTP).',
    RupopiFeature.sharedWalletsExpanded =>
      'Mode kolaborasi Partner opt-in & batas uang saku anak.',
    RupopiFeature.unlimitedAiCapture =>
      'Scan struk & catat suara melampaui kuota bulanan gratis.',
    RupopiFeature.deepInsightsAndForecast =>
      'Tren lintas bulan & radar pengeluaran berulang.',
    RupopiFeature.advancedExport =>
      'Unduh rekap rapi CSV/Excel untuk arsip bulanan.',
    RupopiFeature.multiScenarioTryFirst =>
      'Bandingkan tunai vs cicilan terhadap Sisa Aman.',
    RupopiFeature.smartHabitAutomation =>
      'Pengingat cerdas & kustomisasi penuh widget Rupi.',
  };

  FeatureFlagMode get defaultMode => switch (this) {
    RupopiFeature.offlineMode ||
    RupopiFeature.socialShareCards ||
    RupopiFeature.wishlistToSavings ||
    RupopiFeature.splitBillBasic => FeatureFlagMode.freeForAll,
    RupopiFeature.splitBillItemizedOcr ||
    RupopiFeature.notificationAutoCapture ||
    RupopiFeature.sharedWalletsExpanded ||
    RupopiFeature.unlimitedAiCapture ||
    RupopiFeature.deepInsightsAndForecast ||
    RupopiFeature.advancedExport ||
    RupopiFeature.multiScenarioTryFirst ||
    RupopiFeature.smartHabitAutomation => FeatureFlagMode.proOnly,
  };
}

/// Hasil evaluasi izin akses satu fitur pada environment, feature flag, dan tier aktif.
class RupopiFeatureAccess {
  const RupopiFeatureAccess({
    required this.feature,
    required this.isAllowed,
    required this.isEnvironmentEnabled,
    required this.isProFeature,
    required this.mode,
    this.freeQuotaLimit,
    this.upgradePitch,
  });

  final RupopiFeature feature;
  final bool isAllowed;
  final bool isEnvironmentEnabled;
  final bool isProFeature;
  final FeatureFlagMode mode;
  final int? freeQuotaLimit;
  final String? upgradePitch;

  bool get isLockedByPro =>
      isEnvironmentEnabled && !isAllowed && mode != FeatureFlagMode.off;
}

/// Konfigurasi environment & gerbang fitur Rupopi (siap dipakai di closed beta
/// maupun saat Rupopi Pro diluncurkan).
class RupopiFeatureEnvironment {
  const RupopiFeatureEnvironment({
    this.offlineModeEnabled = true,
    this.splitBillEnabled = true,
    this.notificationAutoCaptureEnabled = true,
    this.sharedWalletsExpandedEnabled = true,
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
        notificationAutoCaptureEnabled: bool.fromEnvironment(
          'RUPOPI_NOTIF_AUTO_CAPTURE',
          defaultValue: true,
        ),
        sharedWalletsExpandedEnabled: bool.fromEnvironment(
          'RUPOPI_FAMILY_WALLET',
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
  final bool notificationAutoCaptureEnabled;
  final bool sharedWalletsExpandedEnabled;

  /// Selama Closed Beta (20–30 peserta), seluruh fitur yang environment-nya
  /// aktif dibuka untuk riset adopsi tanpa paywall. Saat rilis publik, ubah
  /// lewat `--dart-define=RUPOPI_BETA_UNLOCK_ALL=false` agar fitur Pro langsung
  /// tergerbang tanpa mengubah kode.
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
    Map<RupopiFeature, FeatureFlagMode> overrides = const {},
    bool? closedBetaUnlockAllOverride,
  }) {
    final envEnabled = switch (feature) {
      RupopiFeature.offlineMode => offlineModeEnabled,
      RupopiFeature.splitBillBasic ||
      RupopiFeature.splitBillItemizedOcr => splitBillEnabled,
      RupopiFeature.notificationAutoCapture => notificationAutoCaptureEnabled,
      RupopiFeature.sharedWalletsExpanded => sharedWalletsExpandedEnabled,
      _ => true,
    };

    final effectiveMode = overrides[feature] ?? feature.defaultMode;
    final unlockAll = closedBetaUnlockAllOverride ?? closedBetaUnlockAll;

    final (freeLimit, pitch) = switch (feature) {
      RupopiFeature.offlineMode => (null, null),
      RupopiFeature.socialShareCards => (null, null),
      RupopiFeature.wishlistToSavings => (freeMaxActiveWishlists, null),
      RupopiFeature.splitBillBasic => (freeMonthlySplitBills, null),
      RupopiFeature.splitBillItemizedOcr => (
        freeMonthlySplitBills,
        'Pindai struk sekali lalu bagi per menu lengkap dengan pajak, service, dan voucher di Rupopi Pro.',
      ),
      RupopiFeature.notificationAutoCapture => (
        null,
        'Catat pengeluaran & pemasukan otomatis dari notifikasi bank dan e-wallet langsung di perangkat (Android) dengan Rupopi Pro.',
      ),
      RupopiFeature.sharedWalletsExpanded => (
        freeMaxSharedWallets,
        'Buat hingga $proMaxSharedWallets dompet bersama, pantau keuangan partner (opt-in), dan atur uang saku anak di Rupopi Pro.',
      ),
      RupopiFeature.unlimitedAiCapture => (
        freeMonthlyAiScans,
        'Catat lewat AI Scan Struk & Suara tanpa batas tiap bulan di Rupopi Pro.',
      ),
      RupopiFeature.deepInsightsAndForecast => (
        null,
        'Lihat tren lintas tahun, proyeksi arus kas sampai gajian berikutnya, dan radar langganan otomatis.',
      ),
      RupopiFeature.advancedExport => (
        null,
        'Ekspor laporan bulanan rapi ke Excel/CSV dengan ringkasan kategori dan dompet bersama.',
      ),
      RupopiFeature.multiScenarioTryFirst => (
        null,
        'Bandingkan skenario tunai vs cicilan dan dampaknya ke Sisa Aman sebelum checkout.',
      ),
      RupopiFeature.smartHabitAutomation => (
        null,
        'Aktifkan aturan pengingat adaptif, widget kustom penuh, dan auto-kategorisasi kebiasaan.',
      ),
    };

    final isPro = effectiveMode == FeatureFlagMode.proOnly;
    final allowed =
        envEnabled &&
        switch (effectiveMode) {
          FeatureFlagMode.off => false,
          FeatureFlagMode.freeForAll => true,
          FeatureFlagMode.betaOnly => unlockAll || tier == SubscriptionTier.pro,
          FeatureFlagMode.proOnly => tier == SubscriptionTier.pro || unlockAll,
        };

    return RupopiFeatureAccess(
      feature: feature,
      isAllowed: allowed,
      isEnvironmentEnabled: envEnabled && effectiveMode != FeatureFlagMode.off,
      isProFeature: isPro,
      mode: effectiveMode,
      freeQuotaLimit: (tier == SubscriptionTier.pro || unlockAll)
          ? null
          : freeLimit,
      upgradePitch: pitch,
    );
  }
}
