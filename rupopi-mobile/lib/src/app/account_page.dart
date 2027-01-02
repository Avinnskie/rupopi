import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/data/transaction_model.dart';
import 'package:sakuflow/src/lib/app_platform.dart';
import 'package:sakuflow/src/lib/browser_page.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/home_widget_sync_service.dart';
import 'package:sakuflow/src/lib/insight_date_filter.dart';
import 'package:sakuflow/src/lib/payday.dart';
import 'package:sakuflow/src/lib/product_analytics.dart';
import 'package:sakuflow/src/lib/rupopi_avatar.dart';

import '../components/atoms/index.dart';
import '../components/organisms/app_lock_settings_page.dart';
import '../components/organisms/appearance_page.dart';
import '../components/organisms/home_widget_settings_page.dart';
import '../components/organisms/notification_auto_capture_page.dart';
import '../components/organisms/notification_center_page.dart';
import '../components/organisms/split_bill_page.dart';
import '../components/organisms/streak_detail_page.dart';
import '../components/organisms/transaction_calculator_page.dart';
import '../components/organisms/voucher_insight_page.dart';
import '../components/providers/index.dart';
import '../components/templates/index.dart';
import '../lib/feature_environment.dart';
import 'app_lock_pin_page.dart';
import 'guest_notes_prompt.dart';
import 'insight_page.dart';
import 'onboarding_page.dart';
import 'sign_out.dart';

class AccountPage extends StatelessWidget {
  const AccountPage({super.key, this.embeddedInShell = false});

  final bool embeddedInShell;

  static Future<void> open(BuildContext context) {
    return Navigator.of(
      context,
    ).push<void>(MaterialPageRoute<void>(builder: (_) => const AccountPage()));
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final finance = context.watch<FinanceProvider>();
    final notifications = context.watch<NotificationProvider>();
    final appLock = context.watch<AppLockProvider>();
    final appearance = context.watch<AppearanceProvider?>();
    final featureFlags = context.watch<FeatureFlagProvider?>();
    final streak = finance.loggingStreak;
    final isWeb = AppPlatform.isWeb;
    final splitAccess = featureFlags != null
        ? featureFlags.access(
            RupopiFeature.splitBillBasic,
            accountTier: auth.planTier,
          )
        : RupopiFeatureEnvironment.current.evaluate(
            RupopiFeature.splitBillBasic,
            tier: auth.planTier,
          );
    final autoCaptureAccess = featureFlags != null
        ? featureFlags.access(
            RupopiFeature.notificationAutoCapture,
            accountTier: auth.planTier,
          )
        : RupopiFeatureEnvironment.current.evaluate(
            RupopiFeature.notificationAutoCapture,
            tier: auth.planTier,
          );

    return ValueListenableBuilder<bool>(
      valueListenable: ProductAnalytics.instance.consentListenable,
      builder: (context, analyticsEnabled, _) => AccountTemplate(
      embeddedInShell: embeddedInShell,
      isSignedInCloud: auth.isSignedInCloud,
      isLoading: auth.isLoading,
      displayName: auth.displayName,
      chosenName: auth.chosenName,
      emailLabel: auth.emailLabel,
      isEmailVerified: auth.isEmailVerified,
      hasPasswordProvider: auth.hasPasswordProvider,
      hasGoogleProvider: auth.hasGoogleProvider,
      planTier: auth.planTier,
      profile: auth.profile,
      avatarPath: auth.localAvatarPath,
      remotePhotoUrl: auth.remotePhotoUrl,
      usageGoals: auth.usageGoals,
      customGoalNote: auth.customGoalNote,
      activity: ProfileActivity(
        streakDays: streak.currentStreakDays,
        longestStreakDays: streak.longestStreakDays,
        noteCount: finance.totalTransactionCount,
        voucherSaved: finance.totalAllTimeOutflowVoucherSavings,
      ),
      paydayDay: auth.allowanceCycleDay,
      incomeThisMonth: finance.currentMonthIncome,
      accountContents: [
        ('Dompet', finance.wallets.length),
        ('Catatan', finance.totalTransactionCount),
        ('Tabungan', finance.savingsGoals.length),
        ('Budget', finance.budgets.length),
        ('Tagihan & utang', finance.billsDebts.length),
        ('Uang titipan', finance.entrustedFunds.length),
      ],
      notificationValue: notifications.settingsValue,
      appLockValue: appLock.summary,
      appearanceValue: appearance?.mode.label,
      offlineModeValue: !auth.isSignedInCloud
          ? null
          : finance.isManualOfflineMode
          ? (finance.pendingSyncCount > 0
                ? 'Aktif · ${finance.pendingSyncCount} antrean'
                : 'Aktif · Hemat kuota')
          : finance.pendingSyncCount > 0
          ? 'Mati · ${finance.pendingSyncCount} menunggu sinkron'
          : 'Mati · Otomatis sinkron',
      onToggleOfflineMode: !auth.isSignedInCloud
          ? null
          : () async {
              final next = !finance.isManualOfflineMode;
              await finance.setManualOfflineMode(next);
              ProductAnalytics.instance.log(
                ProductEvent.offlineModeToggled(enabled: next),
              );
              if (!context.mounted) return;
              SakuToast.show(
                context,
                title: next ? 'Mode offline aktif' : 'Kembali ke mode online',
                subtitle: next
                    ? 'Catatan tetap aman di perangkat dan akan disinkron saat online'
                    : 'Menyinkronkan perubahan dengan cloud',
                icon: next
                    ? Icons.cloud_off_rounded
                    : Icons.cloud_done_outlined,
              );
            },
      onOpenStreak: () => StreakDetailPage.open(
        context,
        streak: streak,
        onLogNow: () => TransactionCalculatorPage.open(
          context,
          initialType: TransactionType.expense,
        ),
      ),
      onOpenHistory: () => InsightPage.open(
        context,
        initialTab: InsightTab.history,
        initialFilter: const InsightDateFilter.allTime(),
      ),
      onOpenVouchers: () => VoucherInsightPage.open(
        context,
        filter: const InsightDateFilter.allTime(),
      ),
      onOpenNotifications: isWeb
          ? null
          : () => NotificationCenterPage.open(
              context,
              initialTab: NotificationCenterTab.settings,
            ),
      onOpenWidgets: isWeb ? null : () => HomeWidgetSettingsPage.open(context),
      onOpenSplitBill: splitAccess.isEnvironmentEnabled
          ? () => SplitBillPage.open(context)
          : null,
      autoCaptureValue: autoCaptureAccess.isAllowed
          ? (featureFlags?.closedBetaUnlockAll == true ? 'Beta · Pro' : 'Pro')
          : 'Rupopi Pro',
      analyticsConsentValue: analyticsEnabled
          ? 'Aktif · Tanpa nominal'
          : 'Nonaktif',
      onToggleAnalyticsConsent: () async {
        final next = !analyticsEnabled;
        await ProductAnalytics.instance.setConsent(next);
        if (next) {
          ProductAnalytics.instance.log(ProductEvent.sessionStarted());
          unawaited(ProductAnalytics.instance.flush());
        }
        if (!context.mounted) return;
        SakuToast.show(
          context,
          title: next
              ? 'Analitik anonim diaktifkan'
              : 'Analitik anonim dimatikan',
          subtitle: next
              ? 'Hanya mencatat pemakaian fitur & platform — tanpa nominal, saldo, atau email'
              : 'Data penggunaan fitur tidak dikirim lagi dari perangkat ini',
          icon: next ? Icons.insights_outlined : Icons.visibility_off_outlined,
        );
      },
      onOpenAutoCapture: (!isWeb && autoCaptureAccess.isEnvironmentEnabled)
          ? () => NotificationAutoCapturePage.open(context)
          : null,
      onInstall: AppPlatform.canInstall ? installWebApp : null,
      onOpenAppLock: () => _openAppLock(context, appLock),
      onOpenAppearance: appearance == null
          ? null
          : () => AppearancePage.open(context),
      onOpenOnboarding: () => PreferencesPage.open(context),
      onPickPhotoFromGallery: isWeb
          ? null
          : () => _pickPhoto(context, ImageSource.gallery),
      onPickPhotoFromCamera: isWeb
          ? null
          : () => _pickPhoto(context, ImageSource.camera),
      onSyncNow: () async {
        await finance.syncNow();
        if (context.mounted && finance.lastError != null) {
          SakuToast.warning(
            context,
            title: 'Belum bisa memperbarui',
            subtitle: finance.lastError,
          );
        } else if (context.mounted) {
          SakuToast.show(
            context,
            title: 'Data sudah terbaru',
            subtitle: 'Dompet dan catatanmu sudah diperbarui',
            icon: Icons.check_circle_outline_rounded,
          );
        }
      },
      onSaveIdentity: ({required String name, String? avatarPath}) =>
          _saveIdentity(context, name: name, avatarPath: avatarPath),
      onSavePayday: (day) => _savePayday(context, day),
      onSaveIncomeTarget: (target) async {
        final ok = await auth.updateProfile(monthlyIncomeTarget: target);
        if (!context.mounted) return ok;
        if (ok) {
          SakuToast.show(
            context,
            title: target > 0 ? 'Target tersimpan' : 'Target dihapus',
            subtitle: target > 0
                ? '${SakuFormatters.rupiah(target)} tiap bulan'
                : null,
            icon: Icons.check_circle_outline_rounded,
          );
        } else {
          _showFailure(context, auth);
        }
        return ok;
      },
      onSendEmailVerification: () async {
        final sent = await auth.sendEmailVerification();
        if (!sent && context.mounted) _showFailure(context, auth);
        return sent;
      },
      onCheckVerification: ({required bool isQuiet}) async {
        final verified = await auth.refreshEmailVerificationStatus();
        if (!context.mounted || !verified && isQuiet) return;
        SakuToast.show(
          context,
          title: verified ? 'Email sudah terverifikasi' : 'Belum terverifikasi',
          subtitle: verified
              ? 'Terima kasih sudah memastikan emailmu'
              : 'Buka tautan di kotak masuk emailmu lalu cek lagi',
          icon: verified
              ? Icons.verified_rounded
              : Icons.mark_email_unread_outlined,
        );
      },
      onChangePassword:
          ({
            required String currentPassword,
            required String newPassword,
            required String confirmPassword,
          }) async {
            final ok = await auth.changePassword(
              currentPassword: currentPassword,
              newPassword: newPassword,
              confirmPassword: confirmPassword,
            );
            if (!context.mounted) return ok;
            if (ok) {
              SakuToast.show(
                context,
                title: 'Kata sandi sudah diganti',
                icon: Icons.check_circle_outline_rounded,
              );
            } else {
              _showFailure(context, auth);
            }
            return ok;
          },
      onForgotPassword: () async {
        final sent = await auth.sendPasswordResetEmail(auth.emailLabel);
        if (!context.mounted) return sent;
        if (sent) {
          SakuToast.show(
            context,
            title: 'Tautan sudah dikirim',
            subtitle: 'Cek kotak masuk ${auth.emailLabel}',
            icon: Icons.mark_email_unread_outlined,
          );
        } else {
          _showFailure(context, auth);
        }
        return sent;
      },
      onLinkGoogle: isWeb
          ? null
          : () async {
              final linked = await auth.linkGoogleAccount();
              if (!context.mounted) return;
              if (linked) {
                SakuToast.show(
                  context,
                  title: 'Google sudah terhubung',
                  subtitle: 'Kamu bisa masuk pakai akun Google',
                  icon: Icons.check_circle_outline_rounded,
                );
              } else {
                _showFailure(context, auth);
              }
            },
      onSignOut: () async {
        await signOutAndClear(context);
        if (context.mounted) {
          Navigator.of(context).popUntil((route) => route.isFirst);
        }
      },
      onDeleteAccount: ({String? currentPassword}) async {
        final lock = context.read<AppLockProvider?>();
        final beta = context.read<BetaAccessProvider?>();
        final splitBills = context.read<SplitBillProvider?>();
        final researchId = ProductAnalytics.instance.researchId;
        final currentUser = auth.user;
        final ok = await auth.deleteAccount(
          currentPassword: currentPassword,
          deletedByServer: beta != null,
          onDeleteCloudData: () async {
            if (beta == null) {
              await finance.deleteAllCloudDataForCurrentUser();
              return;
            }
            await beta.deleteAccount(currentUser!, researchId: researchId);
            finance.clearSessionState();
          },
        );
        if (ok) {
          splitBills?.clearSessionState();
          await clearTraces(notifications);
          await lock?.disable();
          await ProductAnalytics.instance.clearAllLocalData();
          await beta?.clearLocalInstallation();
        }
        if (context.mounted) {
          if (ok) {
            Navigator.of(context).popUntil((route) => route.isFirst);
          } else {
            _showFailure(context, auth);
          }
        }
        return ok;
      },
      guestNotesValue: finance.guestNotes?.summary,
      onMoveGuestNotes: () => GuestNotesPrompt.open(context),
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
      ),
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

  Future<bool> _saveIdentity(
    BuildContext context, {
    required String name,
    String? avatarPath,
  }) async {
    final auth = context.read<AuthProvider>();
    final finance = context.read<FinanceProvider>();

    if (name.isNotEmpty && name != auth.chosenName) {
      final saved = await auth.updateProfile(fullName: name);
      if (!saved) {
        if (context.mounted) _showFailure(context, auth);
        return false;
      }
      // Widget layar utama ikut menyapa dengan nama baru.
      unawaited(
        HomeWidgetSyncService.instance.syncFromFinance(
          finance,
          userName: auth.displayName,
          force: true,
        ),
      );
    }

    if (avatarPath != null) {
      final saved = avatarPath.isEmpty
          ? await auth.removeProfilePhoto().then((_) => true)
          : RupopiAvatar.isCharacter(avatarPath)
          ? await auth.useCharacterAvatar(avatarPath)
          : await auth.updateProfilePhoto(avatarPath);
      if (!saved) {
        if (context.mounted) {
          SakuToast.warning(
            context,
            title: 'Foto belum bisa disimpan',
            subtitle: 'Coba pilih gambar lain ya.',
          );
        }
        return false;
      }
    }

    // Tanpa pesan: foto dan nama barunya langsung terlihat di atas halaman,
    // dan pesannya justru akan menutupinya.
    return true;
  }

  Future<bool> _savePayday(BuildContext context, int day) async {
    final auth = context.read<AuthProvider>();
    final finance = context.read<FinanceProvider>();
    final notifications = context.read<NotificationProvider>();
    if (!await auth.updateProfile(allowanceCycleDay: day)) {
      if (context.mounted) _showFailure(context, auth);
      return false;
    }
    await finance.syncAllowanceCycleDay(day);
    await notifications.syncWithFinance(
      finance,
      allowanceCycleDay: day,
      forceReschedule: true,
      emitInstantBudgetAlerts: false,
    );
    if (context.mounted) {
      final days = Payday.daysUntil(DateTime.now(), day);
      SakuToast.show(
        context,
        title: 'Gajian tiap tanggal $day',
        subtitle: switch (days) {
          0 => 'Hari ini',
          1 => 'Besok',
          _ => '$days hari lagi',
        },
        icon: Icons.check_circle_outline_rounded,
      );
    }
    return true;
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

  /// Mengembalikan alamat foto yang dipilih. Fotonya baru dipakai setelah
  /// profilnya disimpan.
  Future<String?> _pickPhoto(BuildContext context, ImageSource source) async {
    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        maxWidth: 640,
        maxHeight: 640,
        imageQuality: 85,
      );
      return picked?.path;
    } catch (_) {
      if (context.mounted) {
        SakuToast.warning(
          context,
          title: 'Foto belum bisa dibuka',
          subtitle: 'Pastikan izin kamera atau galeri sudah diaktifkan.',
        );
      }
      return null;
    }
  }
}
