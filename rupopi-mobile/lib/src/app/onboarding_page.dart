import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/balance_screenshot_parser.dart';
import 'package:sakuflow/src/lib/product_analytics.dart';

import '../components/atoms/index.dart';
import '../components/molecules/rupi_loading_view.dart';
import '../components/providers/index.dart';
import '../components/templates/index.dart';
import '../data/cloud_sender.dart';
import '../data/wallet_setup_draft.dart';

/// Pengaturan awal untuk akun yang baru dibuat.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key, this.readScreenshots});

  /// Pengganti pembaca gambar, untuk tes.
  final Future<List<BalanceReading>> Function()? readScreenshots;

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  WalletSetupController? _setup;
  Future<void> _loading = Future.value();
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_prepare()));
  }

  @override
  void dispose() {
    _setup?.dispose();
    super.dispose();
  }

  Future<void> _prepare() async {
    if (!mounted) return;
    final finance = context.read<FinanceProvider>();
    final uid = context.read<AuthProvider>().user!.uid;
    _loading = finance.initialize(withStarters: false);
    // Tanpa sinyal, jawabannya bisa lama. Memilih dompet tidak perlu menunggu.
    await _loading.timeout(const Duration(seconds: 4), onTimeout: () {});
    final setup = await WalletSetupController.resume(
      WalletSetupStore.onboarding(uid),
      source: WalletSetupSource.onboarding,
    );
    if (!mounted) return setup.dispose();
    // Dompetnya sudah ada, misalnya dibuat tepat sebelum aplikasi tertutup.
    if (finance.wallets.isNotEmpty) setup.markWalletsSaved();
    setState(() => _setup = setup);
  }

  Future<void> _finish(String? name) async {
    // Ketukan kedua bisa datang sebelum tombolnya sempat digambar ulang.
    if (_isSaving) return;
    final setup = _setup!;
    final finance = context.read<FinanceProvider>();
    final auth = context.read<AuthProvider>();
    setState(() => _isSaving = true);
    try {
      // Menambah dompet tidak menyentuh yang sudah ada, jadi aman diteruskan
      // walau isi akunnya belum selesai dimuat.
      await _loading.timeout(const Duration(seconds: 10), onTimeout: () {});
      if (!setup.draft.areWalletsSaved) {
        setup.wallets.isEmpty
            ? await finance.initialize()
            : await finance.createWallets(setup.wallets);
        setup.markWalletsSaved();
      }
      final payday = setup.draft.payday;
      if (payday != null) await finance.syncAllowanceCycleDay(payday);
      // Dompet lebih dulu, baru onboarding ditandai selesai. Kalau dibalik dan
      // terputus di tengah, dompet pilihannya tidak pernah dibuat.
      final isDone = await auth.updateProfile(
        fullName: name,
        allowanceCycleDay: payday,
        onboardingCompleted: true,
        usageGoals: setup.draft.goals.isEmpty ? null : [...setup.draft.goals],
      );
      if (!isDone) {
        _warn(auth.errorMessage ?? 'Coba lagi sebentar.');
        return;
      }
      await setup.finish();
    } on SaveFailure catch (failure) {
      _warn(failure.message);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _warn(String reason) {
    if (!mounted) return;
    SakuToast.warning(
      context,
      title: 'Belum tersimpan',
      subtitle: '$reason Isianmu masih ada di sini.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final setup = _setup;
    if (setup == null) {
      return const Scaffold(
        body: RupiLoadingView(message: 'Menyiapkan dompetmu...'),
      );
    }
    return FirstSetupTemplate(
      controller: setup,
      initialName: context.read<AuthProvider>().displayName,
      asksName: !context.read<AuthProvider>().hasOwnName,
      isSaving: _isSaving,
      onFinish: _finish,
      hasGuestNotes: context.read<FinanceProvider>().guestNotes != null,
      readScreenshots: widget.readScreenshots,
    );
  }
}

/// Membuka lagi tujuan pemakaian dan ritme keuangan dari Profil. Tidak
/// menyentuh dompet.
class PreferencesPage extends StatelessWidget {
  const PreferencesPage({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(builder: (_) => const PreferencesPage()),
      );

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    return OnboardingTemplate(
      initialName: auth.displayName,
      initialUsageGoals: auth.usageGoals,
      initialCustomGoalNote: auth.customGoalNote,
      initialCycleDay: auth.profile?.allowanceCycleDay ?? 1,
      initialMonthlyIncomeTarget: auth.profile?.monthlyIncomeTarget ?? 0,
      isLoading: auth.isLoading,
      onComplete:
          ({
            required String fullName,
            required double monthlyIncomeTarget,
            required int allowanceCycleDay,
            required List<String> usageGoals,
            String? customGoalNote,
          }) async {
            await context.read<FinanceProvider>().syncAllowanceCycleDay(
              allowanceCycleDay,
            );
            final isSaved = await auth.updateProfile(
              fullName: fullName,
              monthlyIncomeTarget: monthlyIncomeTarget,
              allowanceCycleDay: allowanceCycleDay,
              usageGoals: usageGoals,
              customGoalNote: customGoalNote,
              clearCustomGoalNote:
                  customGoalNote == null || customGoalNote.trim().isEmpty,
            );
            if (!context.mounted) return;
            if (!isSaved) {
              SakuToast.warning(
                context,
                title: 'Belum bisa menyimpan profil',
                subtitle:
                    auth.errorMessage ??
                    'Periksa koneksi internet lalu coba lagi.',
              );
              return;
            }
            Navigator.of(context).pop();
            SakuToast.show(
              context,
              title: 'Preferensi Rupopi Tersimpan',
              subtitle: usageGoals.isNotEmpty
                  ? '${usageGoals.length} tujuan penggunaan tercatat'
                  : 'Pengaturan akun telah diperbarui',
              icon: Icons.check_circle_rounded,
            );
          },
    );
  }
}
