import 'package:flutter/material.dart';
import 'package:sakuflow/src/data/user_profile_model.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/payday.dart';
import 'package:sakuflow/src/lib/rupopi_assets.dart';

import '../atoms/index.dart';
import '../molecules/index.dart';
import '../organisms/email_verification_card.dart';
import '../organisms/profile_pages.dart';

/// Kebiasaan mencatat yang diringkas di atas halaman Profil.
class ProfileActivity {
  const ProfileActivity({
    this.streakDays = 0,
    this.longestStreakDays = 0,
    this.noteCount = 0,
    this.voucherSaved = 0,
  });

  final int streakDays;
  final int longestStreakDays;
  final int noteCount;
  final double voucherSaved;
}

/// Halaman Profil: siapa kamu, kebiasaan mencatatmu, lalu pengaturan yang
/// dikelompokkan menurut kegunaannya. Yang menghapus data ada di paling bawah.
class AccountTemplate extends StatelessWidget {
  const AccountTemplate({
    super.key,
    this.embeddedInShell = false,
    required this.isSignedInCloud,
    required this.isLoading,
    required this.displayName,
    this.chosenName,
    required this.emailLabel,
    required this.isEmailVerified,
    required this.hasPasswordProvider,
    required this.hasGoogleProvider,
    required this.planTier,
    this.profile,
    this.avatarPath,
    this.remotePhotoUrl,
    this.usageGoals = const [],
    this.customGoalNote,
    this.activity = const ProfileActivity(),
    this.paydayDay,
    this.incomeThisMonth = 0,
    this.accountContents = const [],
    this.notificationValue,
    this.appLockValue,
    this.appearanceValue,
    this.offlineModeValue,
    this.onToggleOfflineMode,
    this.autoCaptureValue,
    this.onOpenAutoCapture,
    this.onOpenSplitBill,
    this.analyticsConsentValue,
    this.onToggleAnalyticsConsent,
    this.onOpenStreak,
    this.onOpenHistory,
    this.onOpenVouchers,
    this.onOpenNotifications,
    this.onOpenWidgets,
    this.onInstall,
    this.onOpenAppLock,
    this.onOpenAppearance,
    this.onOpenOnboarding,
    this.onPickPhotoFromGallery,
    this.onPickPhotoFromCamera,
    required this.onSyncNow,
    required this.onSaveIdentity,
    required this.onSavePayday,
    required this.onSaveIncomeTarget,
    required this.onSendEmailVerification,
    required this.onCheckVerification,
    required this.onChangePassword,
    this.onForgotPassword,
    this.onLinkGoogle,
    required this.onSignOut,
    required this.onDeleteAccount,
    required this.onGoToSignIn,
    required this.onResetDemoData,
    this.guestNotesValue,
    this.onMoveGuestNotes,
  });

  final bool embeddedInShell;
  final bool isSignedInCloud;
  final bool isLoading;
  final String displayName;

  /// Nama yang diisi sendiri. Kosong untuk tamu yang belum mengisinya.
  final String? chosenName;
  final String emailLabel;
  final bool isEmailVerified;
  final bool hasPasswordProvider;
  final bool hasGoogleProvider;
  final SubscriptionTier planTier;
  final UserProfileModel? profile;
  final String? avatarPath;
  final String? remotePhotoUrl;
  final List<String> usageGoals;
  final String? customGoalNote;
  final ProfileActivity activity;

  /// Tanggal gajian rutin, kosong kalau belum diatur.
  final int? paydayDay;
  final double incomeThisMonth;

  /// Isi akun yang ikut hilang kalau akunnya dihapus.
  final List<(String label, int count)> accountContents;
  final String? notificationValue;
  final String? appLockValue;
  final String? appearanceValue;
  final String? offlineModeValue;
  final VoidCallback? onToggleOfflineMode;
  final String? autoCaptureValue;
  final VoidCallback? onOpenAutoCapture;
  final VoidCallback? onOpenSplitBill;
  final String? analyticsConsentValue;
  final VoidCallback? onToggleAnalyticsConsent;

  final VoidCallback? onOpenStreak;
  final VoidCallback? onOpenHistory;
  final VoidCallback? onOpenVouchers;
  final VoidCallback? onOpenNotifications;
  final VoidCallback? onOpenWidgets;

  /// Memasang versi web ke layar utama. Kosong kalau sudah dipasang.
  final VoidCallback? onInstall;
  final VoidCallback? onOpenAppLock;
  final VoidCallback? onOpenAppearance;
  final VoidCallback? onOpenOnboarding;
  final Future<String?> Function()? onPickPhotoFromGallery;
  final Future<String?> Function()? onPickPhotoFromCamera;

  final Future<void> Function() onSyncNow;
  final SaveIdentity onSaveIdentity;
  final Future<bool> Function(int day) onSavePayday;
  final Future<bool> Function(double target) onSaveIncomeTarget;
  final Future<bool> Function() onSendEmailVerification;
  final Future<void> Function({required bool isQuiet}) onCheckVerification;
  final ChangePassword onChangePassword;
  final Future<bool> Function()? onForgotPassword;
  final Future<void> Function()? onLinkGoogle;
  final Future<void> Function() onSignOut;
  final Future<bool> Function({String? currentPassword}) onDeleteAccount;
  final VoidCallback onGoToSignIn;
  final Future<void> Function() onResetDemoData;

  /// Catatan mode tamu yang belum dipindahkan, misalnya "12 catatan".
  final String? guestNotesValue;
  final VoidCallback? onMoveGuestNotes;

  double get _incomeTarget => profile?.monthlyIncomeTarget ?? 0;

  @override
  Widget build(BuildContext context) {
    final content = SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        20,
        embeddedInShell ? 12 : 8,
        20,
        embeddedInShell ? 124 : 32,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (embeddedInShell) ...[
            const Text(
              'Profil',
              style: TextStyle(
                color: SakuColors.ink,
                fontSize: 24,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
              ),
            ),
            const SizedBox(height: 18),
          ],
          _identity(context),
          if (activity.noteCount > 0) ...[
            const SizedBox(height: 20),
            ProfileHighlights(items: _highlights()),
          ],
          if (!isSignedInCloud) ...[
            const SizedBox(height: 14),
            _SignInCard(onTap: onGoToSignIn),
          ] else if (!isEmailVerified) ...[
            const SizedBox(height: 14),
            EmailVerificationCard(
              email: emailLabel,
              onSend: onSendEmailVerification,
              onCheck: onCheckVerification,
            ),
          ],
          const SizedBox(height: 26),
          const FieldLabel('Keuanganmu'),
          FormGroup(children: _moneyRows(context)),
          if (_appRows().isNotEmpty) ...[
            const SizedBox(height: 26),
            const FieldLabel('Aplikasi'),
            FormGroup(children: _appRows()),
          ],
          if (isSignedInCloud) ...[
            const SizedBox(height: 26),
            const FieldLabel('Akun'),
            FormGroup(children: _accountRows(context)),
          ],
          const SizedBox(height: 14),
          _dangerAction(context),
          if (isSignedInCloud) _membership(),
        ],
      ),
    );

    return Scaffold(
      backgroundColor: SakuColors.surface,
      body: SafeArea(
        bottom: !embeddedInShell,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!embeddedInShell) const SakuPageHeader(title: 'Profil'),
            Expanded(
              child: isSignedInCloud
                  ? RefreshIndicator(
                      color: SakuColors.ink,
                      onRefresh: onSyncNow,
                      child: content,
                    )
                  : content,
            ),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------------------- Identitas

  Widget _identity(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Semantics(
            button: true,
            label: 'Edit profil, $displayName',
            excludeSemantics: true,
            child: BouncyTap(
              scaleDown: 0.98,
              onTap: () => _openEditProfile(context),
              child: Row(
                children: [
                  UserAvatar(
                    displayName: displayName,
                    localPhotoPath: avatarPath,
                    remotePhotoUrl: remotePhotoUrl,
                    size: 68,
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _name(),
                        const SizedBox(height: 3),
                        Text(
                          isSignedInCloud
                              ? emailLabel
                              : 'Catatan tersimpan di HP ini',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: SakuColors.inkMuted,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        RoundIconButton(
          icon: Icons.edit_outlined,
          label: 'Edit profil',
          onTap: () => _openEditProfile(context),
        ),
      ],
    );
  }

  Widget _name() {
    return Row(
      children: [
        Flexible(
          child: Text(
            displayName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: SakuColors.ink,
              fontSize: 20,
              height: 1.2,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.45,
            ),
          ),
        ),
        if (planTier == SubscriptionTier.pro) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(
              color: SakuColors.rupi,
              borderRadius: BorderRadius.circular(999),
            ),
            child: const Text(
              'Pro',
              style: TextStyle(
                color: SakuColors.onRupi,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ],
    );
  }

  List<ProfileHighlight> _highlights() => [
    (
      value: '${activity.streakDays} hari',
      label: 'beruntun',
      onTap: onOpenStreak,
    ),
    (
      value: SakuFormatters.formatPlainNumber(activity.noteCount.toDouble()),
      label: 'catatan',
      onTap: onOpenHistory,
    ),
    if (activity.voucherSaved > 0)
      (
        value: 'Rp ${SakuFormatters.axisRupiah(activity.voucherSaved)}',
        label: 'hemat voucher',
        onTap: onOpenVouchers,
      )
    else
      (
        value: '${activity.longestStreakDays} hari',
        label: 'runtutan terlama',
        onTap: onOpenStreak,
      ),
  ];

  // -------------------------------------------------------------- Pengaturan

  List<Widget> _moneyRows(BuildContext context) => [
    SettingsRow(
      icon: Icons.event_repeat_rounded,
      title: paydayDay == null
          ? 'Tanggal Gajian'
          : 'Gajian tiap tanggal $paydayDay',
      value: switch (paydayDay) {
        null => 'Belum diatur',
        final day => switch (Payday.daysUntil(DateTime.now(), day)) {
          0 => 'Hari ini',
          1 => 'Besok',
          final days => '$days hari lagi',
        },
      },
      onTap: () => _changePayday(context),
    ),
    SettingsRow(
      icon: Icons.trending_up_rounded,
      title: 'Target Pemasukan',
      value: _incomeTarget > 0
          ? '${SakuFormatters.axisRupiah(incomeThisMonth)} dari '
                'Rp ${SakuFormatters.axisRupiah(_incomeTarget)}'
          : 'Belum diatur',
      onTap: () => SakuPage.open<void>(
        context,
        (_) => IncomeTargetPage(
          initialTarget: _incomeTarget,
          incomeThisMonth: incomeThisMonth,
          onSave: onSaveIncomeTarget,
        ),
      ),
    ),
    if (onOpenOnboarding != null)
      SettingsRow(
        icon: Icons.flag_outlined,
        title: 'Tujuan Pakai Rupopi',
        value: _goalsSummary(),
        onTap: onOpenOnboarding,
      ),
  ];

  List<Widget> _appRows() => [
    if (onInstall != null)
      SettingsRow(
        icon: Icons.install_mobile_rounded,
        title: 'Pasang di HP',
        onTap: onInstall,
      ),
    if (onOpenNotifications != null)
      SettingsRow(
        icon: Icons.notifications_none_rounded,
        title: 'Notifikasi & Pengingat',
        value: notificationValue,
        onTap: onOpenNotifications,
      ),
    if (onOpenAppLock != null)
      SettingsRow(
        icon: Icons.fingerprint_rounded,
        title: 'Kunci Aplikasi',
        value: appLockValue,
        onTap: onOpenAppLock,
      ),
    if (onOpenAppearance != null)
      SettingsRow(
        icon: Icons.contrast_rounded,
        title: 'Tampilan',
        value: appearanceValue,
        onTap: onOpenAppearance,
      ),
    if (onToggleOfflineMode != null)
      SettingsRow(
        icon: Icons.cloud_off_rounded,
        title: 'Mode Offline',
        value: offlineModeValue,
        onTap: onToggleOfflineMode,
      ),
    if (onOpenWidgets != null)
      SettingsRow(
        icon: Icons.widgets_outlined,
        title: 'Widget Homescreen',
        onTap: onOpenWidgets,
      ),
    if (onOpenSplitBill != null)
      SettingsRow(
        icon: Icons.call_split_rounded,
        title: 'Split Bill',
        value: 'Patungan',
        onTap: onOpenSplitBill,
      ),
    if (onOpenAutoCapture != null)
      SettingsRow(
        icon: Icons.notifications_active_outlined,
        title: 'Auto-Catat Notifikasi',
        value: autoCaptureValue,
        onTap: onOpenAutoCapture,
      ),
    if (onToggleAnalyticsConsent != null)
      SettingsRow(
        icon: Icons.insights_outlined,
        title: 'Analitik Produk Anonim',
        value: analyticsConsentValue,
        onTap: onToggleAnalyticsConsent,
      ),
  ];

  List<Widget> _accountRows(BuildContext context) => [
    if (guestNotesValue != null)
      SettingsRow(
        icon: Icons.move_down_rounded,
        title: 'Pindahkan Catatan Tamu',
        value: guestNotesValue,
        onTap: onMoveGuestNotes,
      ),
    if (hasPasswordProvider)
      SettingsRow(
        icon: Icons.lock_outline_rounded,
        title: 'Ubah Kata Sandi',
        onTap: () => SakuPage.open<void>(
          context,
          (_) => ChangePasswordPage(
            onSave: onChangePassword,
            onForgot: onForgotPassword,
          ),
        ),
      ),
    if (hasGoogleProvider || onLinkGoogle != null)
      SettingsRow(
        icon: Icons.link_rounded,
        title: hasGoogleProvider ? 'Akun Google' : 'Hubungkan Google',
        value: hasGoogleProvider ? 'Terhubung' : null,
        onTap: hasGoogleProvider || isLoading ? null : onLinkGoogle,
      ),
    SettingsRow(
      icon: Icons.logout_rounded,
      title: 'Keluar',
      onTap: () => _confirmSignOut(context),
    ),
  ];

  String _goalsSummary() {
    final note = customGoalNote?.trim() ?? '';
    final count = usageGoals.length + (note.isEmpty ? 0 : 1);
    if (count == 0) return 'Belum dipilih';
    if (count > 1) return '$count dipilih';
    return usageGoals.isEmpty
        ? note
        : RupopiUsageGoalOption.labelForId(usageGoals.first);
  }

  /// Tindakan yang menghapus data, sengaja tidak semenonjol pengaturan.
  Widget _dangerAction(BuildContext context) {
    return Center(
      child: TextButton(
        onPressed: isSignedInCloud
            ? () => _openDeleteAccount(context)
            : () => _confirmResetDemo(context),
        style: TextButton.styleFrom(
          foregroundColor: SakuColors.danger,
          minimumSize: const Size(44, 48),
          padding: const EdgeInsets.symmetric(horizontal: 16),
        ),
        child: Text(
          isSignedInCloud ? 'Hapus Akun' : 'Ulangi Contoh Data',
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  Widget _membership() {
    final since = profile?.createdAt;
    return Text(
      since == null
          ? planTier.label
          : '${planTier.label}, sejak ${SakuFormatters.monthLongLabel(since)}',
      textAlign: TextAlign.center,
      style: const TextStyle(
        color: SakuColors.inkMuted,
        fontSize: 12.5,
        fontWeight: FontWeight.w500,
      ),
    );
  }

  // --------------------------------------------------------------- Tindakan

  void _openEditProfile(BuildContext context) => SakuPage.open<void>(
    context,
    (_) => EditProfilePage(
      initialName: chosenName ?? displayName,
      initialAvatarPath: avatarPath,
      remotePhotoUrl: remotePhotoUrl,
      onPickFromGallery: onPickPhotoFromGallery,
      onPickFromCamera: onPickPhotoFromCamera,
      onSave: onSaveIdentity,
    ),
  );

  Future<void> _changePayday(BuildContext context) async {
    final day = await MonthDayPage.open(context, selected: paydayDay);
    if (day != null && day != paydayDay) await onSavePayday(day);
  }

  Future<void> _confirmSignOut(BuildContext context) async {
    final leaves = await confirmAction(
      context,
      title: 'Keluar dari Rupopi?',
      message:
          'Catatanmu tetap aman di akun ini dan muncul lagi saat kamu masuk kembali.',
      actionLabel: 'Keluar',
    );
    if (leaves) await onSignOut();
  }

  void _openDeleteAccount(BuildContext context) => SakuPage.open<void>(
    context,
    (_) => DeleteAccountPage(
      needsPassword: hasPasswordProvider,
      contents: accountContents,
      onDelete: onDeleteAccount,
    ),
  );

  Future<void> _confirmResetDemo(BuildContext context) async {
    final resets = await confirmDelete(
      context,
      title: 'Ulangi contoh data?',
      message:
          'Semua dompet dan catatan di mode tamu dihapus, termasuk yang kamu buat sendiri, lalu diganti contoh awal Rupopi.',
      actionLabel: 'Ulangi',
    );
    if (resets) await onResetDemoData();
  }
}

/// Ajakan masuk untuk tamu, ditemani Rupi.
class _SignInCard extends StatelessWidget {
  const _SignInCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      decoration: BoxDecoration(
        color: SakuColors.rupiSoft,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Simpan catatanmu lebih aman',
                      style: TextStyle(
                        color: SakuColors.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                        height: 1.25,
                      ),
                    ),
                    SizedBox(height: 5),
                    Text(
                      'Catatan di akun tetap ada walau ganti HP, dan yang sudah kamu buat di sini bisa ikut dipindahkan.',
                      style: TextStyle(
                        color: SakuColors.inkSecondary,
                        fontSize: 13.5,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              // Gambarnya punya ruang kosong di sekeliling Rupi.
              SizedBox.square(
                dimension: 78,
                child: Transform.scale(
                  scale: 1.7,
                  child: Image.asset(
                    RupopiAssets.mascotSparkle,
                    filterQuality: FilterQuality.medium,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          PillButton(
            label: 'Masuk atau Daftar',
            expand: true,
            onPressed: onTap,
          ),
        ],
      ),
    );
  }
}
