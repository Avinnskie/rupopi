import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/balance_screenshot_parser.dart';
import 'package:sakuflow/src/lib/product_analytics.dart';

import '../../data/wallet_model.dart';
import '../../data/wallet_preset.dart';
import '../../data/wallet_setup_draft.dart';
import '../atoms/index.dart';
import '../molecules/index.dart';
import '../providers/index.dart';
import 'balance_scan_page.dart';
import 'wallet_balance_fields.dart';
import 'wallet_choice_view.dart';
import 'wallet_name_page.dart';

/// Isi langkah "saldo", dipakai saat onboarding dan saat menambah dompet.
class WalletSetupBalances extends StatelessWidget {
  const WalletSetupBalances({
    super.key,
    required this.controller,
    this.readScreenshots,
  });

  final WalletSetupController controller;
  final Future<List<BalanceReading>> Function()? readScreenshots;

  static List<BalanceEntry> entriesOf(WalletSetupController controller) => [
    for (final w in controller.draft.wallets) BalanceEntry.draft(w),
  ];

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final entries = entriesOf(controller);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            WalletBalanceFields(
              entries: entries,
              onChanged: controller.setBalance,
              onRename: (id) => editWalletName(
                context,
                controller,
                controller.draft.wallets.firstWhere((w) => w.id == id),
              ),
            ),
            const SizedBox(height: 14),
            BalanceScanButton(
              entries: entries,
              readScreenshots: readScreenshots,
              onRead: (balances) => balances.forEach(controller.setBalance),
            ),
          ],
        );
      },
    );
  }
}

/// Menambah beberapa dompet sekaligus ke akun yang sudah berjalan. Dompet yang
/// sudah ada tidak disentuh.
class WalletAddManyPage extends StatefulWidget {
  const WalletAddManyPage({super.key, required this.controller});

  final WalletSetupController controller;

  /// Mengembalikan jumlah dompet yang dibuat, atau null kalau batal.
  static Future<int?> open(BuildContext context) async {
    final finance = context.read<FinanceProvider>();
    final uid = context.read<AuthProvider>().user?.uid;
    final controller = await WalletSetupController.resume(
      WalletSetupStore.addMore(uid),
      source: WalletSetupSource.addMore,
      takenNames: finance.wallets.map((w) => w.name),
    );
    if (!context.mounted) return null;
    return SakuPage.open<int>(
      context,
      (_) => WalletAddManyPage(controller: controller),
    );
  }

  @override
  State<WalletAddManyPage> createState() => _WalletAddManyPageState();
}

class _WalletAddManyPageState extends State<WalletAddManyPage> {
  WalletSetupController get _setup => widget.controller;

  @override
  void dispose() {
    _setup.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final wallets = _setup.wallets;
    final isSaved = await trySaving(
      context,
      () => context.read<FinanceProvider>().createWallets(wallets),
    );
    if (!isSaved) return;
    await _setup.finish();
    if (!mounted) return;
    Navigator.of(context).pop(wallets.length);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _setup,
      builder: (context, _) {
        final count = _setup.draft.wallets.length;
        // Semua dompet bisa saja dibatalkan dari halaman saldo.
        final isChoosing = _setup.draft.step == 0 || count == 0;
        return PopScope(
          canPop: isChoosing,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _setup.goTo(WalletSetupStep.selection);
          },
          child: SakuPage(
            key: ValueKey(isChoosing),
            title: isChoosing ? 'Tambah Beberapa Dompet' : 'Isi Saldonya',
            footer: isChoosing
                ? PillButton(
                    label: count == 0 ? 'Pilih dompetnya' : 'Lanjut ($count)',
                    expand: true,
                    onPressed: count == 0
                        ? null
                        : () => _setup.goTo(WalletSetupStep.balances),
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      KnownBalanceTotal(
                        entries: WalletSetupBalances.entriesOf(_setup),
                      ),
                      const SizedBox(height: 12),
                      PillButton(
                        label: 'Simpan $count dompet',
                        expand: true,
                        onPressed: _save,
                      ),
                    ],
                  ),
            child: isChoosing
                ? WalletChoiceView(controller: _setup)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const BalanceHint(),
                      const SizedBox(height: 18),
                      WalletSetupBalances(controller: _setup),
                    ],
                  ),
          ),
        );
      },
    );
  }
}

/// Beda antara kosong dan belum tahu, dijelaskan sekali di atas isian.
class BalanceHint extends StatelessWidget {
  const BalanceHint({super.key});

  @override
  Widget build(BuildContext context) => const Text(
    'Belum sempat mengecek? Biarkan kosong. Kalau uangnya memang habis, isi 0.',
    style: TextStyle(
      color: SakuColors.inkSecondary,
      fontSize: 14.5,
      height: 1.45,
    ),
  );
}

/// Mengisi saldo beberapa dompet yang sudah ada dalam satu halaman. Yang
/// dikosongkan tidak berubah, dan tidak ada yang tercatat sebagai pemasukan.
class WalletBalancesPage extends StatefulWidget {
  const WalletBalancesPage({super.key, required this.wallets});

  final List<WalletModel> wallets;

  /// Membuka dompet yang saldonya belum diisi. Kalau semuanya sudah, yang
  /// dibuka dompet yang isinya masih nol.
  static Future<void> open(BuildContext context) async {
    final finance = context.read<FinanceProvider>();
    final unfilled = finance.unfilledWallets;
    final wallets = unfilled.isNotEmpty
        ? unfilled
        : [
            for (final w in finance.activeWallets)
              if (w.balance == 0) w,
          ];
    if (wallets.isEmpty) return;
    final count = await SakuPage.open<int>(
      context,
      (_) => WalletBalancesPage(wallets: wallets),
    );
    if (count == null || !context.mounted) return;
    SakuToast.show(
      context,
      title: count == 1 ? 'Saldonya tersimpan' : '$count saldo tersimpan',
      icon: Icons.check_circle_rounded,
    );
  }

  @override
  State<WalletBalancesPage> createState() => _WalletBalancesPageState();
}

class _WalletBalancesPageState extends State<WalletBalancesPage> {
  final Map<String, double> _balances = {};

  void _set(String id, double? balance) => setState(() {
    balance == null ? _balances.remove(id) : _balances[id] = balance;
  });

  Future<void> _save() async {
    final isSaved = await trySaving(
      context,
      () => context.read<FinanceProvider>().setWalletBalances(_balances),
    );
    if (!mounted || !isSaved) return;
    Navigator.of(context).pop(_balances.length);
  }

  @override
  Widget build(BuildContext context) {
    final entries = [
      for (final w in widget.wallets)
        BalanceEntry(
          id: w.id,
          name: w.name,
          color: w.theme.accentColor,
          preset: WalletPreset.mentionedIn(w.name),
          balance: _balances[w.id],
        ),
    ];
    return SakuPage(
      title: 'Isi Saldo Awal',
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          KnownBalanceTotal(entries: entries),
          const SizedBox(height: 12),
          PillButton(
            label: _balances.isEmpty
                ? 'Isi minimal satu saldo'
                : 'Simpan ${_balances.length} saldo',
            expand: true,
            onPressed: _balances.isEmpty ? null : _save,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const BalanceHint(),
          const SizedBox(height: 18),
          WalletBalanceFields(entries: entries, onChanged: _set),
          const SizedBox(height: 14),
          BalanceScanButton(
            entries: entries,
            onRead: (found) => setState(() => _balances.addAll(found)),
          ),
        ],
      ),
    );
  }
}
