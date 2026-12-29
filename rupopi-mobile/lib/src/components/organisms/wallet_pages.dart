import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';

import '../../data/transaction_model.dart';
import '../../data/wallet_model.dart';
import '../atoms/index.dart';
import '../molecules/index.dart';
import '../providers/finance_provider.dart';
import 'success_confirmation_overlay.dart';
import 'transaction_calculator_page.dart';
import 'transaction_detail_page.dart';
import 'wallet_setup_pages.dart';

/// Saldo satu dompet dan transaksi terakhirnya.
class WalletDetailPage extends StatelessWidget {
  const WalletDetailPage({super.key, required this.wallet});

  static const _visibleTransactions = 30;

  final WalletModel wallet;

  static Future<void> open(BuildContext context, WalletModel wallet) =>
      SakuPage.open<void>(context, (_) => WalletDetailPage(wallet: wallet));

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    final current = provider.walletsById[wallet.id] ?? wallet;
    final transactions = provider.transactions
        .where(
          (t) => t.walletId == wallet.id || t.destinationWalletId == wallet.id,
        )
        .take(_visibleTransactions)
        .toList();

    return SakuPage(
      title: current.name,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: current.theme.accentColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                'Saldo saat ini',
                style: TextStyle(
                  color: SakuColors.inkMuted,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              provider.isWalletBalanceHidden(wallet.id) &&
                      current.isBalanceKnown
                  ? SakuFormatters.hiddenRupiah
                  : current.balanceLabel,
              style: const TextStyle(
                color: SakuColors.ink,
                fontSize: 36,
                fontWeight: FontWeight.w800,
                letterSpacing: -1.2,
                height: 1.15,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 22),
          if (!current.isBalanceKnown)
            PillButton(
              label: 'Isi Saldo Awal',
              icon: Icons.add_rounded,
              expand: true,
              onPressed: () => WalletBalancePage.open(context, current),
            )
          else
            Row(
              children: [
                Expanded(
                  child: PillButton(
                    label: 'Isi Saldo',
                    icon: Icons.add_rounded,
                    expand: true,
                    onPressed: () => TransactionCalculatorPage.open(
                      context,
                      initialType: TransactionType.income,
                      initialWalletId: wallet.id,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: PillButton(
                    label: 'Atur Saldo',
                    icon: Icons.edit_outlined,
                    variant: PillButtonVariant.light,
                    expand: true,
                    onPressed: () => WalletBalancePage.open(context, current),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 30),
          const FieldLabel('Transaksi terakhir'),
          if (transactions.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Text(
                'Belum ada transaksi pada dompet ini.',
                textAlign: TextAlign.center,
                style: TextStyle(color: SakuColors.inkMuted, fontSize: 13.5),
              ),
            )
          else
            for (final (i, tx) in transactions.indexed) ...[
              if (i > 0)
                const Divider(height: 1, indent: 58, color: SakuColors.border),
              TransactionRow(
                transaction: tx,
                wallet: provider.walletsById[tx.walletId],
                onTap: () => TransactionDetailPage.open(
                  context,
                  transaction: tx,
                  walletsById: provider.walletsById,
                  onDelete: provider.deleteTransaction,
                ),
              ),
            ],
        ],
      ),
    );
  }
}

/// Menyamakan saldo di Rupopi dengan isi dompet atau rekening yang asli.
class WalletBalancePage extends StatefulWidget {
  const WalletBalancePage({super.key, required this.wallet});

  final WalletModel wallet;

  static Future<void> open(BuildContext context, WalletModel wallet) =>
      SakuPage.open<void>(context, (_) => WalletBalancePage(wallet: wallet));

  @override
  State<WalletBalancePage> createState() => _WalletBalancePageState();
}

class _WalletBalancePageState extends State<WalletBalancePage> {
  late final _balanceCtrl = TextEditingController(
    text: widget.wallet.isBalanceKnown
        ? SakuFormatters.formatPlainNumber(widget.wallet.balance)
        : '',
  );
  String? _balanceError;

  @override
  void dispose() {
    _balanceCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_balanceCtrl.text.trim().isEmpty) {
      setState(() => _balanceError = 'Saldo perlu diisi');
      SakuToast.warning(
        context,
        title: 'Saldo perlu diisi',
        subtitle: 'Masukkan nominal saldo saat ini (boleh 0).',
      );
      return;
    }
    final balance = SakuFormatters.parseRupiahInput(
      _balanceCtrl.text,
      allowNegative: true,
      fallback: widget.wallet.balance,
    );
    final finance = context.read<FinanceProvider>();
    final isSaved = await trySaving(
      context,
      () => finance.updateWalletBalance(
        widget.wallet.id,
        balance,
      ),
    );
    if (!mounted || !isSaved) return;
    Navigator.of(context).pop();
    await SuccessConfirmationOverlay.show(
      context,
      amount: balance,
      title: 'Saldo Diperbarui',
      subtitle: '${widget.wallet.name} siap digunakan',
    );
  }

  @override
  Widget build(BuildContext context) {
    return SakuPage(
      title: 'Atur Saldo',
      footer: PillButton(
        label: 'Simpan Saldo',
        expand: true,
        onPressed: _submit,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 16),
          AmountField(
            controller: _balanceCtrl,
            label: 'Saldo ${widget.wallet.name}',
            errorText: _balanceError,
            helper: 'Samakan dengan isi dompet atau rekeningmu yang asli.',
            allowNegative: true,
            autofocus: true,
            onChanged: () => setState(() => _balanceError = null),
          ),
        ],
      ),
    );
  }
}

/// Menambah dompet, rekening, atau e-wallet baru.
class WalletFormPage extends StatefulWidget {
  const WalletFormPage({super.key});

  /// Mengembalikan nama dompet yang baru dibuat, atau null kalau batal.
  static Future<String?> open(BuildContext context) =>
      SakuPage.open<String>(context, (_) => const WalletFormPage());

  @override
  State<WalletFormPage> createState() => _WalletFormPageState();
}

class _WalletFormPageState extends State<WalletFormPage> {
  final _nameCtrl = TextEditingController();
  final _suffixCtrl = TextEditingController();
  final _balanceCtrl = TextEditingController();
  WalletType _type = WalletType.ewallet;
  WalletCardTheme _theme = WalletCardTheme.violet;
  String? _nameError;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _suffixCtrl.dispose();
    _balanceCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = 'Nama dompet perlu diisi');
      SakuToast.warning(
        context,
        title: 'Nama dompet perlu diisi',
        subtitle: 'Masukkan nama dompet atau rekening terlebih dahulu.',
      );
      return;
    }
    final amount = _balanceCtrl.text.trim();
    final finance = context.read<FinanceProvider>();
    WalletModel? wallet;
    final isSaved = await trySaving(
      context,
      () async => wallet = await finance.addWallet(
        name: name,
        type: _type,
        accountSuffix: _suffixCtrl.text,
        initialBalance: amount.isEmpty
            ? null
            : SakuFormatters.parseRupiahInput(amount),
        theme: _theme,
      ),
    );
    if (!mounted || !isSaved) return;
    Navigator.of(context).pop(name);
    SakuToast.show(
      context,
      title: 'Dompet $name Ditambahkan',
      subtitle: wallet?.balanceLabel,
    );
  }

  Future<void> _addMany() async {
    final count = await WalletAddManyPage.open(context);
    if (count == null || !mounted) return;
    Navigator.of(context).pop('$count dompet baru');
  }

  @override
  Widget build(BuildContext context) {
    final isCash = _type == WalletType.cash;
    return SakuPage(
      title: 'Dompet Baru',
      header: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
        child: SegmentedPill<WalletType>(
          selected: _type,
          onChanged: (type) => setState(() => _type = type),
          items: const [
            (value: WalletType.cash, label: 'Tunai'),
            (value: WalletType.bank, label: 'Bank'),
            (value: WalletType.ewallet, label: 'E-Wallet'),
          ],
        ),
      ),
      footer: PillButton(
        label: 'Simpan Dompet',
        expand: true,
        onPressed: _submit,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 12),
          AmountField(
            controller: _balanceCtrl,
            label: 'Saldo awal',
            helper: 'Kosongkan kalau belum tahu. Isi 0 kalau memang habis.',
            onChanged: () => setState(() {}),
          ),
          const SizedBox(height: 28),
          FormGroup(
            children: [
              FormTextRow(
                icon: Icons.account_balance_wallet_outlined,
                label: switch (_type) {
                  WalletType.cash => 'Nama Dompet',
                  WalletType.bank => 'Nama Rekening',
                  WalletType.ewallet => 'Nama E-Wallet',
                },
                hint: switch (_type) {
                  WalletType.cash => 'Dompet saku, celengan...',
                  WalletType.bank => 'BCA, Mandiri, Jago...',
                  WalletType.ewallet => 'GoPay, OVO, DANA...',
                },
                controller: _nameCtrl,
                errorText: _nameError,
                onChanged: () => setState(() => _nameError = null),
                textCapitalization: TextCapitalization.words,
              ),
              FormTextRow(
                icon: Icons.credit_card_outlined,
                label: isCash ? 'Label Kartu' : '4 Digit Terakhir',
                hint: isCash ? 'CASH (opsional)' : '8821 (opsional)',
                controller: _suffixCtrl,
                textCapitalization: TextCapitalization.characters,
              ),
            ],
          ),
          const SizedBox(height: 26),
          const FieldLabel('Warna kartu'),
          Row(
            children: [
              for (final theme in WalletCardTheme.values)
                ColorChoice(
                  colors: theme.gradient,
                  selected: theme == _theme,
                  onTap: () => setState(() => _theme = theme),
                ),
            ],
          ),
          const SizedBox(height: 18),
          TextButton.icon(
            onPressed: _addMany,
            icon: const Icon(Icons.library_add_outlined, size: 18),
            label: const Text('Tambah beberapa dompet sekaligus'),
          ),
        ],
      ),
    );
  }
}
