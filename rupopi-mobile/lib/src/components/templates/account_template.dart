import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sakuflow/src/data/user_profile_model.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/auth_validators.dart';
import 'package:sakuflow/src/lib/formatters.dart';

import '../atoms/index.dart';
import '../molecules/index.dart';

/// Minimalist, human-friendly Profile & Account screen for Rupopi.
/// Clean pure-white surface, hairline grouped settings, quiet pull-to-refresh,
/// and natural everyday Indonesian language without technical/sync jargon.
class AccountTemplate extends StatelessWidget {
  const AccountTemplate({
    super.key,
    this.embeddedInShell = false,
    required this.isSignedInCloud,
    required this.isLoading,
    required this.isSyncing,
    required this.displayName,
    required this.emailLabel,
    required this.syncStatusLabel,
    required this.isEmailVerified,
    required this.hasPasswordProvider,
    required this.hasGoogleProvider,
    required this.planTier,
    this.profile,
    this.localPhotoPath,
    this.remotePhotoUrl,
    this.usageGoals = const [],
    this.customGoalNote,
    this.errorMessage,
    this.infoMessage,
    this.notificationSummary,
    this.onOpenNotifications,
    this.onOpenWidgets,
    this.appLockSummary,
    this.onOpenAppLock,
    this.onOpenOnboarding,
    this.onPickPhotoFromGallery,
    this.onPickPhotoFromCamera,
    this.onRemovePhoto,
    required this.onSyncNow,
    required this.onUpdateProfile,
    required this.onSendEmailVerification,
    required this.onRefreshVerification,
    required this.onChangePassword,
    required this.onLinkGoogle,
    required this.onSignOut,
    required this.onDeleteAccount,
    required this.onGoToSignIn,
    required this.onResetDemoData,
  });

  final bool embeddedInShell;
  final bool isSignedInCloud;
  final bool isLoading;
  final bool isSyncing;
  final String displayName;
  final String emailLabel;
  final String syncStatusLabel;
  final bool isEmailVerified;
  final bool hasPasswordProvider;
  final bool hasGoogleProvider;
  final SubscriptionTier planTier;
  final UserProfileModel? profile;
  final String? localPhotoPath;
  final String? remotePhotoUrl;
  final List<String> usageGoals;
  final String? customGoalNote;
  final String? errorMessage;
  final String? infoMessage;
  final String? notificationSummary;
  final VoidCallback? onOpenNotifications;
  final VoidCallback? onOpenWidgets;
  final String? appLockSummary;
  final VoidCallback? onOpenAppLock;
  final VoidCallback? onOpenOnboarding;
  final Future<void> Function()? onPickPhotoFromGallery;
  final Future<void> Function()? onPickPhotoFromCamera;
  final Future<void> Function()? onRemovePhoto;

  final Future<void> Function() onSyncNow;
  final Future<bool> Function({
    required String fullName,
    required double monthlyIncomeTarget,
    required int allowanceCycleDay,
  }) onUpdateProfile;
  final Future<void> Function() onSendEmailVerification;
  final Future<void> Function() onRefreshVerification;
  final Future<bool> Function({
    required String currentPassword,
    required String newPassword,
    required String confirmPassword,
  }) onChangePassword;
  final Future<void> Function() onLinkGoogle;
  final Future<void> Function() onSignOut;
  final Future<bool> Function({String? currentPassword}) onDeleteAccount;
  final VoidCallback onGoToSignIn;
  final Future<void> Function() onResetDemoData;

  String _goalsSummary() {
    if (usageGoals.isNotEmpty) {
      final preview = usageGoals
          .map(RupopiUsageGoalOption.labelForId)
          .take(2)
          .join(', ');
      return usageGoals.length > 2
          ? '$preview +${usageGoals.length - 2}'
          : preview;
    }
    if (customGoalNote?.trim().isNotEmpty == true) {
      return customGoalNote!.trim();
    }
    return 'Sesuaikan dengan kebutuhanmu';
  }

  String _paydaySummary() {
    final day = profile?.allowanceCycleDay ?? 1;
    final target = profile?.monthlyIncomeTarget ?? 0;
    if (target > 0) {
      return 'Tiap tgl $day, target ${SakuFormatters.compactRupiah(target)}';
    }
    return 'Tiap tanggal $day';
  }

  @override
  Widget build(BuildContext context) {
    final canEditPhoto =
        onPickPhotoFromGallery != null || onPickPhotoFromCamera != null;

    final scrollBody = SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        embeddedInShell ? 118 : 32,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Minimalist Top Header (no noisy status chips)
          Row(
            children: [
              if (!embeddedInShell) ...[
                BouncyTap(
                  scaleDown: 0.9,
                  onTap: () => Navigator.of(context).pop(),
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: SakuColors.surface,
                      shape: BoxShape.circle,
                      border: Border.all(color: SakuColors.border),
                    ),
                    child: const Icon(
                      Icons.arrow_back_rounded,
                      size: 19,
                      color: SakuColors.ink,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Text(
                  embeddedInShell ? 'Profil' : 'Akun',
                  style: const TextStyle(
                    color: SakuColors.ink,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          if (errorMessage != null) ...[
            _QuietMessageBanner(message: errorMessage!, isError: true),
            const SizedBox(height: 14),
          ],
          if (infoMessage != null) ...[
            _QuietMessageBanner(message: infoMessage!, isError: false),
            const SizedBox(height: 14),
          ],

          // Open Minimalist Identity Header (directly on pure white canvas)
          Row(
            children: [
              Tooltip(
                message: 'Ubah foto profil',
                child: BouncyTap(
                  scaleDown: 0.92,
                  onTap: canEditPhoto
                      ? () => _openProfilePhotoSheet(context)
                      : null,
                  child: UserAvatar(
                    displayName: displayName,
                    localPhotoPath: localPhotoPath,
                    remotePhotoUrl: remotePhotoUrl,
                    size: 56,
                    showCameraBadge: canEditPhoto,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: SakuColors.ink,
                        fontSize: 18.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.35,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isSignedInCloud ? emailLabel : 'Belum masuk akun',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: SakuColors.inkMuted,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              if (isSignedInCloud) ...[
                const SizedBox(width: 8),
                Tooltip(
                  message: 'Edit profil',
                  child: BouncyTap(
                    scaleDown: 0.92,
                    onTap: () => _openEditProfileSheet(context),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: SakuColors.softSurface,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.edit_outlined,
                        size: 18,
                        color: SakuColors.ink,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),

          // Quiet inline email verification nudge (only when unverified)
          if (isSignedInCloud && !isEmailVerified) ...[
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
              decoration: BoxDecoration(
                color: SakuColors.subtleSurface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: SakuColors.border),
              ),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: SakuColors.warning,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Email belum diverifikasi',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: SakuColors.ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: isLoading ? null : onSendEmailVerification,
                    style: TextButton.styleFrom(
                      foregroundColor: SakuColors.inkSecondary,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text(
                      'Kirim',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  TextButton(
                    onPressed: isLoading ? null : onRefreshVerification,
                    style: TextButton.styleFrom(
                      foregroundColor: SakuColors.ink,
                      backgroundColor: SakuColors.limeSoft,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    child: const Text(
                      'Cek',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 20),

          if (!isSignedInCloud) ...[
            // Calm Guest Sign-In Card (warm, human language)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: SakuColors.subtleSurface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: SakuColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Simpan catatanmu lebih aman',
                    style: TextStyle(
                      color: SakuColors.ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'Masuk dengan Google atau email supaya catatan, dompet, dan tabunganmu tetap ada meski ganti perangkat.',
                    style: TextStyle(
                      color: SakuColors.inkMuted,
                      fontSize: 13,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 16),
                  BouncyTap(
                    scaleDown: 0.97,
                    onTap: onGoToSignIn,
                    child: Container(
                      width: double.infinity,
                      height: 48,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: SakuColors.ink,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        'Masuk atau Daftar',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            // Minimalist Settings Group for Guest
            const _SectionTitle('Pengaturan'),
            const SizedBox(height: 8),
            _HairlineGroupCard(
              children: [
                if (onOpenNotifications != null) ...[
                  _ProfileRowTile(
                    icon: Icons.notifications_none_rounded,
                    title: 'Notifikasi & Pengingat',
                    subtitle:
                        notificationSummary ?? 'Atur pengingat harian & lainnya',
                    onTap: onOpenNotifications!,
                  ),
                  const _RowDivider(),
                ],
                if (onOpenWidgets != null) ...[
                  _ProfileRowTile(
                    icon: Icons.widgets_outlined,
                    title: 'Widget Homescreen',
                    subtitle: 'Streak Rupi, pintasan cepat, & tabungan',
                    onTap: onOpenWidgets!,
                  ),
                  const _RowDivider(),
                ],
                if (onOpenAppLock != null) ...[
                  _ProfileRowTile(
                    icon: Icons.fingerprint_rounded,
                    title: 'Kunci Aplikasi',
                    subtitle: appLockSummary ?? 'Lindungi catatanmu dengan PIN',
                    onTap: onOpenAppLock!,
                  ),
                  const _RowDivider(),
                ],
                if (onOpenOnboarding != null) ...[
                  _ProfileRowTile(
                    icon: Icons.auto_awesome_outlined,
                    title: 'Tujuan Pakai Rupopi',
                    subtitle: _goalsSummary(),
                    onTap: onOpenOnboarding!,
                  ),
                  const _RowDivider(),
                ],
                _ProfileRowTile(
                  icon: Icons.refresh_rounded,
                  title: 'Ulangi contoh data',
                  subtitle: 'Kembali ke contoh awal Rupopi',
                  onTap: onResetDemoData,
                ),
              ],
            ),
          ] else ...[
            // Calm Minimalist Plan Strip
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: SakuColors.subtleSurface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: SakuColors.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          planTier.label,
                          style: const TextStyle(
                            color: SakuColors.ink,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          planTier.tagline,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: SakuColors.inkMuted,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: SakuColors.limeSoft,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      planTier == SubscriptionTier.pro ? 'Pro' : 'Aktif',
                      style: const TextStyle(
                        color: SakuColors.ink,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            // Settings Group
            const _SectionTitle('Pengaturan'),
            const SizedBox(height: 8),
            _HairlineGroupCard(
              children: [
                if (onOpenNotifications != null) ...[
                  _ProfileRowTile(
                    icon: Icons.notifications_none_rounded,
                    title: 'Notifikasi & Pengingat',
                    subtitle:
                        notificationSummary ?? 'Atur pengingat harian & lainnya',
                    onTap: onOpenNotifications!,
                  ),
                  const _RowDivider(),
                ],
                if (onOpenWidgets != null) ...[
                  _ProfileRowTile(
                    icon: Icons.widgets_outlined,
                    title: 'Widget Homescreen',
                    subtitle: 'Streak Rupi, pintasan cepat, & tabungan',
                    onTap: onOpenWidgets!,
                  ),
                  const _RowDivider(),
                ],
                if (onOpenOnboarding != null) ...[
                  _ProfileRowTile(
                    icon: Icons.auto_awesome_outlined,
                    title: 'Tujuan Pakai Rupopi',
                    subtitle: _goalsSummary(),
                    onTap: onOpenOnboarding!,
                  ),
                  const _RowDivider(),
                ],
                _ProfileRowTile(
                  icon: Icons.calendar_today_outlined,
                  title: 'Tanggal Gajian / Kiriman',
                  subtitle: _paydaySummary(),
                  onTap: () => _openEditProfileSheet(context),
                ),
              ],
            ),
            const SizedBox(height: 22),

            // Security & Account Group
            const _SectionTitle('Akun & Keamanan'),
            const SizedBox(height: 8),
            _HairlineGroupCard(
              children: [
                if (onOpenAppLock != null) ...[
                  _ProfileRowTile(
                    icon: Icons.fingerprint_rounded,
                    title: 'Kunci Aplikasi',
                    subtitle: appLockSummary ?? 'Lindungi catatanmu dengan PIN',
                    onTap: onOpenAppLock!,
                  ),
                  const _RowDivider(),
                ],
                if (hasPasswordProvider) ...[
                  _ProfileRowTile(
                    icon: Icons.lock_outline_rounded,
                    title: 'Ubah Kata Sandi',
                    subtitle: 'Ganti kata sandi masuk akunmu',
                    onTap: () => _openChangePasswordSheet(context),
                  ),
                  const _RowDivider(),
                ],
                if (!hasGoogleProvider) ...[
                  _ProfileRowTile(
                    icon: Icons.g_mobiledata_rounded,
                    title: 'Hubungkan Google',
                    subtitle: 'Masuk lebih cepat pakai akun Google',
                    onTap: onLinkGoogle,
                  ),
                  const _RowDivider(),
                ],
                _ProfileRowTile(
                  icon: Icons.logout_rounded,
                  title: 'Keluar',
                  onTap: () => _confirmSignOut(context),
                ),
                const _RowDivider(),
                _ProfileRowTile(
                  icon: Icons.delete_outline_rounded,
                  title: 'Hapus Akun',
                  iconColor: SakuColors.danger,
                  titleColor: SakuColors.danger,
                  onTap: () => _openDeleteAccountSheet(context),
                ),
              ],
            ),
          ],
        ],
      ),
    );

    return Scaffold(
      backgroundColor: SakuColors.surface,
      body: SafeArea(
        bottom: !embeddedInShell,
        child: isSignedInCloud
            ? RefreshIndicator(
                color: SakuColors.ink,
                onRefresh: onSyncNow,
                child: scrollBody,
              )
            : scrollBody,
      ),
    );
  }

  void _openProfilePhotoSheet(BuildContext context) {
    final hasCustomPhoto =
        localPhotoPath != null && localPhotoPath!.trim().isNotEmpty;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: SakuColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SheetHandle(),
                const SizedBox(height: 6),
                UserAvatar(
                  displayName: displayName,
                  localPhotoPath: localPhotoPath,
                  remotePhotoUrl: remotePhotoUrl,
                  size: 72,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Foto Profil',
                  style: TextStyle(
                    color: SakuColors.ink,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Pilih foto terbaikmu untuk tampilan profil & beranda',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: SakuColors.inkMuted,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 18),
                Container(
                  decoration: BoxDecoration(
                    color: SakuColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: SakuColors.border),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (onPickPhotoFromGallery != null)
                        _PhotoActionRow(
                          icon: Icons.photo_library_outlined,
                          label: 'Pilih dari Galeri',
                          onTap: () {
                            Navigator.of(ctx).pop();
                            onPickPhotoFromGallery!();
                          },
                        ),
                      if (onPickPhotoFromGallery != null &&
                          onPickPhotoFromCamera != null)
                        const Divider(
                          height: 1,
                          indent: 52,
                          color: SakuColors.border,
                        ),
                      if (onPickPhotoFromCamera != null)
                        _PhotoActionRow(
                          icon: Icons.photo_camera_outlined,
                          label: 'Ambil Foto dengan Kamera',
                          onTap: () {
                            Navigator.of(ctx).pop();
                            onPickPhotoFromCamera!();
                          },
                        ),
                      if (hasCustomPhoto && onRemovePhoto != null) ...[
                        const Divider(
                          height: 1,
                          indent: 52,
                          color: SakuColors.border,
                        ),
                        _PhotoActionRow(
                          icon: Icons.delete_outline_rounded,
                          label: 'Hapus Foto Profil',
                          isDestructive: true,
                          onTap: () {
                            Navigator.of(ctx).pop();
                            onRemovePhoto!();
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openEditProfileSheet(BuildContext context) {
    final nameCtrl = TextEditingController(text: displayName);
    final incomeCtrl = TextEditingController(
      text: (profile?.monthlyIncomeTarget ?? 0) > 0
          ? SakuFormatters.formatPlainNumber(profile!.monthlyIncomeTarget)
          : '',
    );
    var cycleDay = profile?.allowanceCycleDay ?? 1;
    String? nameError;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SakuColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  12,
                  20,
                  20 + MediaQuery.of(ctx).viewInsets.bottom,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SheetHandle(),
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Edit Profil',
                              style: TextStyle(
                                color: SakuColors.ink,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ),
                          if (onPickPhotoFromGallery != null ||
                              onPickPhotoFromCamera != null)
                            TextButton.icon(
                              onPressed: () {
                                Navigator.of(ctx).pop();
                                _openProfilePhotoSheet(context);
                              },
                              icon: const Icon(
                                Icons.camera_alt_outlined,
                                size: 16,
                              ),
                              label: const Text(
                                'Ubah Foto',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      AppTextField(
                        controller: nameCtrl,
                        label: 'Nama Panggilan',
                        prefixIcon: Icons.person_outline_rounded,
                        errorText: nameError,
                        onChanged: (_) {
                          if (nameError != null) {
                            setModalState(() => nameError = null);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      AppTextField(
                        controller: incomeCtrl,
                        label: 'Target Pemasukan Bulanan (opsional)',
                        hint: '5.000.000',
                        prefixIcon: Icons.trending_up_rounded,
                        isCurrency: true,
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Tanggal gajian / kiriman',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: SakuColors.inkSecondary,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            'Tiap tgl $cycleDay',
                            style: const TextStyle(
                              color: SakuColors.ink,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      SliderTheme(
                        data: SliderTheme.of(ctx).copyWith(
                          trackHeight: 4,
                          tickMarkShape: SliderTickMarkShape.noTickMark,
                          thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 7.5,
                            elevation: 1,
                          ),
                        ),
                        child: Slider(
                          value: cycleDay.toDouble(),
                          min: 1,
                          max: 28,
                          activeColor: SakuColors.ink,
                          inactiveColor: SakuColors.softSurface,
                          onChanged: (v) {
                            HapticFeedback.selectionClick();
                            setModalState(() => cycleDay = v.round());
                          },
                        ),
                      ),
                      const SizedBox(height: 10),
                      BouncyTap(
                        scaleDown: 0.97,
                        onTap: isLoading
                            ? null
                            : () async {
                                if (nameCtrl.text.trim().isEmpty) {
                                  setModalState(
                                    () =>
                                        nameError = 'Nama panggilan perlu diisi',
                                  );
                                  SakuToast.warning(
                                    ctx,
                                    title: 'Nama panggilan perlu diisi',
                                    subtitle:
                                        'Masukkan nama panggilanmu terlebih dahulu.',
                                  );
                                  return;
                                }
                                final ok = await onUpdateProfile(
                                  fullName: nameCtrl.text,
                                  monthlyIncomeTarget:
                                      SakuFormatters.parseRupiahInput(
                                    incomeCtrl.text,
                                  ),
                                  allowanceCycleDay: cycleDay,
                                );
                                if (ok && ctx.mounted) {
                                  Navigator.of(ctx).pop();
                                }
                              },
                        child: Container(
                          width: double.infinity,
                          height: 50,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: SakuColors.ink,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Text(
                            'Simpan',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _openChangePasswordSheet(BuildContext context) {
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    var obscure = true;
    String? localErr;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SakuColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  12,
                  20,
                  20 + MediaQuery.of(ctx).viewInsets.bottom,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SheetHandle(),
                      const Text(
                        'Ubah Kata Sandi',
                        style: TextStyle(
                          color: SakuColors.ink,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 14),
                      AppTextField(
                        controller: currentCtrl,
                        label: 'Kata Sandi Saat Ini',
                        prefixIcon: Icons.lock_outline_rounded,
                        obscureText: obscure,
                        suffixIcon: IconButton(
                          onPressed: () =>
                              setModalState(() => obscure = !obscure),
                          icon: Icon(
                            obscure
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 19,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      AppTextField(
                        controller: newCtrl,
                        label: 'Kata Sandi Baru',
                        hint: 'Min. 8 karakter (huruf & angka)',
                        prefixIcon: Icons.lock_reset_rounded,
                        obscureText: obscure,
                        onChanged: (_) => setModalState(() => localErr = null),
                      ),
                      const SizedBox(height: 8),
                      PasswordStrengthMeter(password: newCtrl.text),
                      const SizedBox(height: 12),
                      AppTextField(
                        controller: confirmCtrl,
                        label: 'Ulangi Kata Sandi Baru',
                        prefixIcon: Icons.verified_user_outlined,
                        obscureText: obscure,
                        errorText: localErr,
                        onChanged: (_) => setModalState(() => localErr = null),
                      ),
                      const SizedBox(height: 16),
                      PillButton(
                        label: 'Perbarui Kata Sandi',
                        icon: Icons.check_rounded,
                        variant: PillButtonVariant.darkSolid,
                        expand: true,
                        isLoading: isLoading,
                        onPressed: () async {
                          final passErr = AuthValidators.validateSignUpPassword(
                            newCtrl.text,
                          );
                          final confErr =
                              AuthValidators.validateConfirmPassword(
                            newCtrl.text,
                            confirmCtrl.text,
                          );
                          if (currentCtrl.text.isEmpty ||
                              passErr != null ||
                              confErr != null) {
                            final errMsg = currentCtrl.text.isEmpty
                                ? 'Masukkan kata sandi saat ini.'
                                : (passErr ?? confErr)!;
                            setModalState(() => localErr = errMsg);
                            SakuToast.warning(
                              ctx,
                              title: 'Periksa kata sandi',
                              subtitle: errMsg,
                            );
                            return;
                          }
                          final ok = await onChangePassword(
                            currentPassword: currentCtrl.text,
                            newPassword: newCtrl.text,
                            confirmPassword: confirmCtrl.text,
                          );
                          if (ok && ctx.mounted) Navigator.of(ctx).pop();
                        },
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _confirmSignOut(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: SakuColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          'Keluar dari Rupopi?',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: const Text(
          'Semua catatanmu tetap aman di akun ini dan akan muncul lagi saat kamu masuk kembali.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: SakuColors.ink),
            onPressed: () async {
              Navigator.of(ctx).pop();
              await onSignOut();
            },
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
  }

  void _openDeleteAccountSheet(BuildContext context) {
    final confirmTextCtrl = TextEditingController();
    final passwordCtrl = TextEditingController();
    String? localErr;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SakuColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  12,
                  20,
                  20 + MediaQuery.of(ctx).viewInsets.bottom,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SheetHandle(),
                      const Text(
                        'Hapus Akun',
                        style: TextStyle(
                          color: SakuColors.danger,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Semua dompet, transaksi, tabungan, budget, dan tagihan di akun ini akan dihapus permanen dan tidak bisa dikembalikan.',
                        style: TextStyle(
                          color: SakuColors.inkMuted,
                          fontSize: 12.5,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 14),
                      AppTextField(
                        controller: confirmTextCtrl,
                        label: 'Ketik HAPUS untuk konfirmasi',
                        hint: 'HAPUS',
                        prefixIcon: Icons.warning_amber_rounded,
                        errorText: localErr,
                        onChanged: (_) => setModalState(() => localErr = null),
                      ),
                      if (hasPasswordProvider) ...[
                        const SizedBox(height: 12),
                        AppTextField(
                          controller: passwordCtrl,
                          label: 'Kata Sandi Akun',
                          prefixIcon: Icons.lock_outline_rounded,
                          obscureText: true,
                        ),
                      ],
                      const SizedBox(height: 16),
                      PillButton(
                        label: 'Hapus Akun Permanen',
                        icon: Icons.delete_outline_rounded,
                        variant: PillButtonVariant.danger,
                        expand: true,
                        isLoading: isLoading,
                        onPressed: () async {
                          if (confirmTextCtrl.text.trim().toUpperCase() !=
                              'HAPUS') {
                            const errMsg = 'Ketik kata HAPUS dengan benar.';
                            setModalState(() => localErr = errMsg);
                            SakuToast.warning(
                              ctx,
                              title: 'Konfirmasi belum sesuai',
                              subtitle: errMsg,
                            );
                            return;
                          }
                          if (hasPasswordProvider &&
                              passwordCtrl.text.isEmpty) {
                            const errMsg = 'Kata sandi akun perlu diisi.';
                            setModalState(() => localErr = errMsg);
                            SakuToast.warning(
                              ctx,
                              title: 'Kata sandi perlu diisi',
                              subtitle:
                                  'Masukkan kata sandi untuk melanjutkan.',
                            );
                            return;
                          }
                          final ok = await onDeleteAccount(
                            currentPassword: passwordCtrl.text,
                          );
                          if (ok && ctx.mounted) Navigator.of(ctx).pop();
                        },
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        label,
        style: const TextStyle(
          color: SakuColors.inkMuted,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _HairlineGroupCard extends StatelessWidget {
  const _HairlineGroupCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: SakuColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: SakuColors.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: children,
      ),
    );
  }
}

class _RowDivider extends StatelessWidget {
  const _RowDivider();

  @override
  Widget build(BuildContext context) {
    return const Divider(
      height: 1,
      indent: 48,
      endIndent: 16,
      color: SakuColors.border,
    );
  }
}

class _QuietMessageBanner extends StatelessWidget {
  const _QuietMessageBanner({required this.message, required this.isError});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final color = isError ? SakuColors.danger : SakuColors.positive;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isError
                ? Icons.error_outline_rounded
                : Icons.check_circle_outline_rounded,
            size: 17,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: color,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileRowTile extends StatelessWidget {
  const _ProfileRowTile({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
    this.iconColor,
    this.titleColor,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final Color? iconColor;
  final Color? titleColor;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(
              icon,
              size: 19,
              color: iconColor ?? SakuColors.inkSecondary,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: titleColor ?? SakuColors.ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: SakuColors.inkMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              Icons.chevron_right_rounded,
              size: 19,
              color: SakuColors.inkMuted,
            ),
          ],
        ),
      ),
    );
  }
}

class _PhotoActionRow extends StatelessWidget {
  const _PhotoActionRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isDestructive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    final fg = isDestructive ? SakuColors.danger : SakuColors.ink;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 20, color: fg),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: fg,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: isDestructive ? SakuColors.danger : SakuColors.inkMuted,
            ),
          ],
        ),
      ),
    );
  }
}
