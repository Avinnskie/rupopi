import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sakuflow/src/data/user_profile_model.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';

import '../atoms/index.dart';
import '../molecules/index.dart';
import '../organisms/profile_pages.dart';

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
                      ? () => _openProfilePhoto(context)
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
                    onTap: () => _openEditProfile(context),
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
                  onTap: () => _openEditProfile(context),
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
                    onTap: () => SakuPage.open<void>(
                      context,
                      (_) => ChangePasswordPage(onSave: onChangePassword),
                    ),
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
                  onTap: () => SakuPage.open<void>(
                    context,
                    (_) => DeleteAccountPage(
                      needsPassword: hasPasswordProvider,
                      onDelete: onDeleteAccount,
                    ),
                  ),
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

  void _openProfilePhoto(BuildContext context) {
    final hasLocalPhoto = localPhotoPath?.trim().isNotEmpty ?? false;
    SakuPage.open<void>(
      context,
      (_) => ProfilePhotoPage(
        displayName: displayName,
        localPhotoPath: localPhotoPath,
        remotePhotoUrl: remotePhotoUrl,
        onPickFromGallery: onPickPhotoFromGallery,
        onPickFromCamera: onPickPhotoFromCamera,
        onRemove: hasLocalPhoto ? onRemovePhoto : null,
      ),
    );
  }

  void _openEditProfile(BuildContext context) {
    final canChangePhoto =
        onPickPhotoFromGallery != null || onPickPhotoFromCamera != null;
    SakuPage.open<void>(
      context,
      (_) => EditProfilePage(
        initialName: displayName,
        initialIncomeTarget: profile?.monthlyIncomeTarget ?? 0,
        initialCycleDay: profile?.allowanceCycleDay ?? 1,
        onSave: onUpdateProfile,
        onChangePhoto: canChangePhoto ? () => _openProfilePhoto(context) : null,
      ),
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
