import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../components/atoms/index.dart';
import '../components/providers/index.dart';
import '../components/templates/index.dart';

class OnboardingPage extends StatelessWidget {
  const OnboardingPage({super.key, this.isRevisitMode = false});

  final bool isRevisitMode;

  /// Launches the interactive onboarding flow from Profil so existing users
  /// can preview the animations and update their Rupopi usage goals anytime.
  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const OnboardingPage(isRevisitMode: true),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final finance = context.read<FinanceProvider>();

    return OnboardingTemplate(
      initialName: auth.displayName,
      initialUsageGoals: auth.usageGoals,
      initialCustomGoalNote: auth.customGoalNote,
      initialCycleDay: auth.profile?.allowanceCycleDay ?? 1,
      initialMonthlyIncomeTarget: auth.profile?.monthlyIncomeTarget ?? 0,
      initialStep: 1,
      isRevisitMode: isRevisitMode,
      isLoading: auth.isLoading,
      onComplete: ({
        required String fullName,
        required double monthlyIncomeTarget,
        required int allowanceCycleDay,
        required double initialMainBalance,
        required List<String> usageGoals,
        String? customGoalNote,
      }) async {
        // Initialize wallets & apply optional initial balance BEFORE marking
        // onboardingCompleted=true so AppEntryGate enters Beranda with data
        // already prepared and without racing AppShell.initState().
        if (!isRevisitMode) {
          await finance.initialize();
        }
        await finance.syncAllowanceCycleDay(allowanceCycleDay);
        if (!isRevisitMode &&
            initialMainBalance > 0 &&
            finance.wallets.isNotEmpty) {
          await finance.updateWalletBalance(
            finance.wallets.first.id,
            initialMainBalance,
          );
        }

        final ok = await auth.updateProfile(
          fullName: fullName,
          monthlyIncomeTarget: monthlyIncomeTarget,
          allowanceCycleDay: allowanceCycleDay,
          onboardingCompleted: true,
          usageGoals: usageGoals,
          customGoalNote: customGoalNote,
          clearCustomGoalNote:
              customGoalNote == null || customGoalNote.trim().isEmpty,
        );

        if (!ok) {
          if (context.mounted) {
            SakuToast.warning(
              context,
              title: 'Belum bisa menyimpan profil',
              subtitle: auth.errorMessage ??
                  'Periksa koneksi internet lalu coba lagi.',
            );
          }
          return;
        }

        if (isRevisitMode && context.mounted) {
          Navigator.of(context).pop();
          SakuToast.show(
            context,
            title: 'Preferensi Rupopi Tersimpan',
            subtitle: usageGoals.isNotEmpty
                ? '${usageGoals.length} tujuan penggunaan tercatat'
                : 'Pengaturan akun telah diperbarui',
            icon: Icons.check_circle_rounded,
          );
        }
      },
      onSkip: () async {
        if (isRevisitMode) {
          if (context.mounted) Navigator.of(context).pop();
          return;
        }
        await finance.initialize();
        final ok = await auth.updateProfile(onboardingCompleted: true);
        if (!ok && context.mounted) {
          SakuToast.warning(
            context,
            title: 'Belum bisa melanjutkan',
            subtitle: auth.errorMessage ??
                'Periksa koneksi internet lalu coba lagi.',
          );
        }
      },
    );
  }
}
