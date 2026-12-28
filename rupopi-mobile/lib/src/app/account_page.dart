import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../components/atoms/index.dart';
import '../components/organisms/app_lock_settings_page.dart';
import '../components/organisms/home_widget_settings_page.dart';
import '../components/organisms/notification_center_page.dart';
import '../components/providers/index.dart';
import '../components/templates/index.dart';
import 'app_lock_pin_page.dart';
import 'onboarding_page.dart';

class AccountPage extends StatelessWidget {
  const AccountPage({super.key, this.embeddedInShell = false});

  final bool embeddedInShell;

  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const AccountPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final finance = context.watch<FinanceProvider>();
    final notifications = context.watch<NotificationProvider>();
    final appLock = context.watch<AppLockProvider>();

    return AccountTemplate(
      embeddedInShell: embeddedInShell,
      isSignedInCloud: auth.isSignedInCloud,
      isLoading: auth.isLoading,
      isSyncing: finance.isSyncing,
      displayName: auth.displayName,
      emailLabel: auth.emailLabel,
      syncStatusLabel: auth.syncStatusLabel,
      isEmailVerified: auth.isEmailVerified,
      hasPasswordProvider: auth.hasPasswordProvider,
      hasGoogleProvider: auth.hasGoogleProvider,
      planTier: auth.planTier,
      profile: auth.profile,
      localPhotoPath: auth.localAvatarPath,
      remotePhotoUrl: auth.remotePhotoUrl,
      usageGoals: auth.usageGoals,
      customGoalNote: auth.customGoalNote,
      errorMessage: auth.errorMessage,
      infoMessage: auth.infoMessage,
      notificationSummary: notifications.settingsSummary,
      onOpenNotifications: () => NotificationCenterPage.open(
        context,
        initialTab: NotificationCenterTab.settings,
      ),
      onOpenWidgets: () => HomeWidgetSettingsPage.open(context),
      appLockSummary: appLock.summary,
      onOpenAppLock: () => _openAppLock(context, appLock),
      onOpenOnboarding: () => OnboardingPage.open(context),
      onPickPhotoFromGallery: () =>
          _pickProfilePhoto(context, auth, ImageSource.gallery),
      onPickPhotoFromCamera: () =>
          _pickProfilePhoto(context, auth, ImageSource.camera),
      onRemovePhoto: () async {
        await auth.removeProfilePhoto();
        if (context.mounted) {
          SakuToast.show(
            context,
            title: 'Foto profil dihapus',
            subtitle: 'Kembali menggunakan inisial namamu',
            icon: Icons.check_circle_outline_rounded,
          );
        }
      },
      onSyncNow: () async {
        await finance.syncNow();
        if (context.mounted) {
          SakuToast.show(
            context,
            title: 'Data sudah terbaru',
            subtitle: 'Dompet dan catatanmu sudah diperbarui',
            icon: Icons.check_circle_outline_rounded,
          );
        }
      },
      onUpdateProfile: ({
        required String fullName,
        required double monthlyIncomeTarget,
        required int allowanceCycleDay,
      }) async {
        final ok = await auth.updateProfile(
          fullName: fullName,
          monthlyIncomeTarget: monthlyIncomeTarget,
          allowanceCycleDay: allowanceCycleDay,
        );
        if (ok) {
          await finance.syncAllowanceCycleDay(allowanceCycleDay);
          await notifications.syncWithFinance(
            finance,
            allowanceCycleDay: allowanceCycleDay,
            forceReschedule: true,
            emitInstantBudgetAlerts: false,
          );
          if (context.mounted) {
            SakuToast.show(
              context,
              title: 'Profil diperbarui',
              subtitle: 'Tanggal rutin tiap tanggal $allowanceCycleDay',
            );
          }
        } else if (context.mounted) {
          _showFailure(context, auth);
        }
        return ok;
      },
      onSendEmailVerification: () async {
        await auth.sendEmailVerification();
      },
      onRefreshVerification: () async {
        final verified = await auth.refreshEmailVerificationStatus();
        if (context.mounted) {
          SakuToast.show(
            context,
            title: verified
                ? 'Email sudah terverifikasi'
                : 'Email belum terverifikasi',
            subtitle: verified
                ? 'Akun Rupopi kamu sudah aktif sepenuhnya'
                : 'Buka tautan di kotak masuk emailmu lalu cek lagi',
            icon: verified
                ? Icons.verified_rounded
                : Icons.mark_email_unread_outlined,
          );
        }
      },
      onChangePassword: ({
        required String currentPassword,
        required String newPassword,
        required String confirmPassword,
      }) async {
        final ok = await auth.changePassword(
          currentPassword: currentPassword,
          newPassword: newPassword,
          confirmPassword: confirmPassword,
        );
        if (!ok && context.mounted) _showFailure(context, auth);
        return ok;
      },
      onLinkGoogle: () async {
        await auth.linkGoogleAccount();
      },
      onSignOut: () async {
        finance.clearSessionState();
        await auth.signOut();
        if (context.mounted) {
          Navigator.of(context).popUntil((route) => route.isFirst);
        }
      },
      onDeleteAccount: ({String? currentPassword}) async {
        final ok = await auth.deleteAccount(
          currentPassword: currentPassword,
          onDeleteCloudData: finance.deleteAllCloudDataForCurrentUser,
        );
        if (context.mounted) {
          if (ok) {
            Navigator.of(context).popUntil((route) => route.isFirst);
          } else {
            _showFailure(context, auth);
          }
        }
        return ok;
      },
      onGoToSignIn: () {
        auth.exitGuestToAuth();
        Navigator.of(context).popUntil((route) => route.isFirst);
      },
      onResetDemoData: () async {
        await finance.resetDemoData();
        if (context.mounted) {
          SakuToast.show(
            context,
            title: 'Contoh data diulang',
            subtitle: 'Kembali ke contoh awal Rupopi',
          );
        }
      },
    );
  }

  /// Isian akun dibuka di halaman sendiri, jadi pesan gagalnya harus muncul di
  /// atasnya dan tidak hanya di halaman Profil.
  static void _showFailure(BuildContext context, AuthProvider auth) {
    SakuToast.warning(
      context,
      title: 'Belum berhasil',
      subtitle: auth.errorMessage ?? 'Coba lagi sebentar lagi.',
    );
  }

  Future<void> _openAppLock(BuildContext context, AppLockProvider lock) async {
    if (lock.isEnabled) {
      await AppLockSettingsPage.open(
        context,
        onChangePin: () => AppLockPinPage.change(context),
        onConfirmTurnOff: () => AppLockPinPage.verify(
          context,
          title: 'Masukkan PIN untuk mematikan kunci',
        ),
      );
      return;
    }
    final created = await AppLockPinPage.create(context);
    if (created && context.mounted) {
      SakuToast.show(
        context,
        title: 'Kunci aplikasi aktif',
        subtitle: 'Terkunci setelah ditinggal ${lock.delay.label}',
        icon: Icons.lock_outline_rounded,
      );
    }
  }

  Future<void> _pickProfilePhoto(
    BuildContext context,
    AuthProvider auth,
    ImageSource source,
  ) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        maxWidth: 640,
        maxHeight: 640,
        imageQuality: 85,
      );
      if (picked == null) return;
      final saved = await auth.updateProfilePhoto(picked.path);
      if (!context.mounted) return;
      if (saved) {
        SakuToast.show(
          context,
          title: 'Foto profil diperbarui',
          subtitle: 'Tampilan profil dan berandamu sudah diperbarui',
          icon: Icons.check_circle_outline_rounded,
        );
      } else {
        SakuToast.warning(
          context,
          title: 'Foto belum bisa disimpan',
          subtitle: 'Coba pilih gambar lain ya.',
        );
      }
    } catch (_) {
      if (context.mounted) {
        SakuToast.warning(
          context,
          title: 'Akses foto tidak tersedia',
          subtitle: 'Pastikan izin kamera atau galeri sudah diaktifkan.',
        );
      }
    }
  }
}
