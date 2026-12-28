import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';

import '../../data/entrusted_fund_model.dart';
import '../atoms/index.dart';
import '../molecules/index.dart';
import '../providers/finance_provider.dart';
import 'success_confirmation_overlay.dart';

/// Menandai uang milik orang lain yang sedang tersimpan di dompet pengguna.
class EntrustedFundFormPage extends StatefulWidget {
  const EntrustedFundFormPage({super.key});

  static Future<void> open(BuildContext context) async {
    if (context.read<FinanceProvider>().wallets.isEmpty) return;
    await SakuPage.open<void>(context, (_) => const EntrustedFundFormPage());
  }

  @override
  State<EntrustedFundFormPage> createState() => _EntrustedFundFormPageState();
}

class _EntrustedFundFormPageState extends State<EntrustedFundFormPage> {
  final _titleCtrl = TextEditingController();
  final _ownerCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  late String _walletId = context.read<FinanceProvider>().wallets.first.id;
  EntrustedPurpose _purpose = EntrustedPurpose.sharedBill;
  bool _addToBalance = true;
  String? _titleError;
  String? _amountError;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _ownerCtrl.dispose();
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final amount = SakuFormatters.parseRupiahInput(_amountCtrl.text);
    final title = _titleCtrl.text.trim();
    final missingTitle = title.isEmpty;
    final missingAmount = amount <= 0;
    if (missingTitle || missingAmount) {
      setState(() {
        _titleError = missingTitle ? 'Tujuan titipan perlu diisi' : null;
        _amountError = missingAmount ? 'Nominal titipan perlu diisi' : null;
      });
      SakuToast.warning(
        context,
        title: missingTitle && missingAmount
            ? 'Lengkapi data titipan'
            : missingTitle
            ? 'Tujuan titipan perlu diisi'
            : 'Nominal titipan perlu diisi',
        subtitle: missingTitle && missingAmount
            ? 'Tujuan titipan dan nominal wajib diisi.'
            : missingTitle
            ? 'Tulis tujuan uang titipan terlebih dahulu.'
            : 'Masukkan nominal titipan lebih dari Rp 0.',
      );
      return;
    }
    final note = _noteCtrl.text.trim();
    final finance = context.read<FinanceProvider>();
    final isSaved = await trySaving(
      context,
      () => finance.addEntrustedFund(
        walletId: _walletId,
        title: title,
        ownerName: _ownerCtrl.text.trim(),
        purpose: _purpose,
        amount: amount,
        addToWalletBalance: _addToBalance,
        note: note.isEmpty ? null : note,
      ),
    );
    if (!mounted || !isSaved) return;
    Navigator.of(context).pop();
    SakuToast.show(
      context,
      title: 'Uang Titipan Ditandai',
      subtitle: '$title - ${SakuFormatters.rupiah(amount)}',
      icon: Icons.handshake_outlined,
    );
  }

  @override
  Widget build(BuildContext context) {
    return SakuPage(
      title: 'Catat Uang Titipan',
      footer: PillButton(
        label: 'Simpan Uang Titipan',
        expand: true,
        onPressed: _submit,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          AmountField(
            controller: _amountCtrl,
            label: 'Nominal titipan',
            errorText: _amountError,
            helper: 'Uang ini tidak dihitung sebagai uangmu.',
            onChanged: () => setState(() => _amountError = null),
          ),
          const SizedBox(height: 28),
          FormGroup(
            children: [
              FormTextRow(
                icon: Icons.label_outline_rounded,
                label: 'Tujuan Titipan',
                hint: 'Patungan kos, uang kas...',
                controller: _titleCtrl,
                errorText: _titleError,
                onChanged: () => setState(() => _titleError = null),
              ),
              FormTextRow(
                icon: Icons.person_outline_rounded,
                label: 'Dari Siapa',
                hint: 'Budi, Ibu, panitia acara...',
                controller: _ownerCtrl,
                textCapitalization: TextCapitalization.words,
              ),
              FormTextRow(
                icon: Icons.notes_rounded,
                label: 'Catatan',
                hint: 'Opsional',
                controller: _noteCtrl,
              ),
            ],
          ),
          const SizedBox(height: 26),
          const FieldLabel('Jenis titipan'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final purpose in EntrustedPurpose.values)
                ChoicePill(
                  label: purpose.label,
                  selected: purpose == _purpose,
                  onTap: () => setState(() => _purpose = purpose),
                ),
            ],
          ),
          const SizedBox(height: 26),
          const FieldLabel('Disimpan di dompet'),
          WalletChoiceStrip(
            wallets: context.watch<FinanceProvider>().wallets,
            selectedId: _walletId,
            onSelected: (id) => setState(() => _walletId = id),
          ),
          const SizedBox(height: 14),
          FormGroup(
            children: [
              FormSwitchRow(
                title: 'Tambahkan ke saldo dompet',
                subtitle: 'Matikan kalau uangnya sudah ada di saldo itu.',
                value: _addToBalance,
                onChanged: (value) => setState(() => _addToBalance = value),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Meneruskan uang titipan ke pemiliknya, sekaligus atau bertahap.
class EntrustedFundReleasePage extends StatefulWidget {
  const EntrustedFundReleasePage({super.key, required this.fund});

  final EntrustedFundModel fund;

  static Future<void> open(BuildContext context, EntrustedFundModel fund) =>
      SakuPage.open<void>(context, (_) => EntrustedFundReleasePage(fund: fund));

  @override
  State<EntrustedFundReleasePage> createState() =>
      _EntrustedFundReleasePageState();
}

class _EntrustedFundReleasePageState extends State<EntrustedFundReleasePage> {
  late final _amountCtrl = TextEditingController(
    text: SakuFormatters.formatPlainNumber(widget.fund.remainingAmount),
  );
  bool _deductWallet = true;
  String? _amountError;

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final amount = SakuFormatters.parseRupiahInput(_amountCtrl.text);
    if (amount <= 0) {
      setState(() => _amountError = 'Nominal pencairan perlu diisi');
      SakuToast.warning(
        context,
        title: 'Nominal pencairan perlu diisi',
        subtitle: 'Masukkan nominal lebih dari Rp 0.',
      );
      return;
    }
    final finance = context.read<FinanceProvider>();
    final isSaved = await trySaving(
      context,
      () => finance.releaseEntrustedFund(
        id: widget.fund.id,
        customAmount: amount,
        deductWalletBalance: _deductWallet,
      ),
    );
    if (!mounted || !isSaved) return;
    Navigator.of(context).pop();
    await SuccessConfirmationOverlay.show(
      context,
      amount: amount,
      title: 'Titipan Diteruskan',
      subtitle: '${widget.fund.title} - ${widget.fund.ownerName}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final fund = widget.fund;
    final wallet = context
        .watch<FinanceProvider>()
        .walletsById[fund.walletId]
        ?.name;
    return SakuPage(
      title: 'Cairkan Titipan',
      footer: PillButton(
        label: 'Konfirmasi Pencairan',
        expand: true,
        onPressed: _submit,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageIntro(
            leading: CategoryAvatar(
              icon: fund.purpose.icon,
              color: SakuColors.cardViolet,
              assetPath: fund.purpose.assetPath,
              size: 60,
            ),
            title: fund.title,
            subtitle: fund.ownerName.isEmpty ? null : 'Dari ${fund.ownerName}',
          ),
          const SizedBox(height: 28),
          AmountField(
            controller: _amountCtrl,
            label: 'Nominal yang diteruskan',
            errorText: _amountError,
            helper:
                'Sisa titipan ${SakuFormatters.rupiah(fund.remainingAmount)}',
            onChanged: () => setState(() => _amountError = null),
          ),
          const SizedBox(height: 28),
          FormGroup(
            children: [
              FormSwitchRow(
                title: wallet == null
                    ? 'Potong saldo dompet'
                    : 'Potong saldo $wallet',
                subtitle: 'Tidak masuk hitungan pengeluaranmu.',
                value: _deductWallet,
                onChanged: (value) => setState(() => _deductWallet = value),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
