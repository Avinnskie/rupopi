import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/rupopi_assets.dart';

import '../../data/bill_debt_model.dart';
import '../atoms/index.dart';
import '../molecules/index.dart';
import '../providers/finance_provider.dart';
import 'success_confirmation_overlay.dart';

/// Membayar tagihan atau hutang, atau menerima pembayaran piutang.
class BillDebtSettlePage extends StatefulWidget {
  const BillDebtSettlePage({super.key, required this.item});

  final BillDebtModel item;

  static Future<void> open(BuildContext context, BillDebtModel item) async {
    if (context.read<FinanceProvider>().wallets.isEmpty) return;
    await SakuPage.open<void>(context, (_) => BillDebtSettlePage(item: item));
  }

  @override
  State<BillDebtSettlePage> createState() => _BillDebtSettlePageState();
}

class _BillDebtSettlePageState extends State<BillDebtSettlePage> {
  late final _amountCtrl = TextEditingController(
    text: SakuFormatters.formatPlainNumber(widget.item.remainingAmount),
  );
  late String _walletId = context.read<FinanceProvider>().wallets.first.id;
  String? _amountError;

  bool get _isReceivable => widget.item.kind == BillDebtKind.receivable;

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final amount = SakuFormatters.parseRupiahInput(_amountCtrl.text);
    if (amount <= 0) {
      setState(() => _amountError = 'Nominal pembayaran perlu diisi');
      SakuToast.warning(
        context,
        title: 'Nominal pembayaran perlu diisi',
        subtitle: 'Masukkan nominal lebih dari Rp 0.',
      );
      return;
    }
    final finance = context.read<FinanceProvider>();
    final isSaved = await trySaving(
      context,
      () => finance.settleBillDebt(
        id: widget.item.id,
        walletId: _walletId,
        customAmount: amount,
      ),
    );
    if (!mounted || !isSaved) return;
    Navigator.of(context).pop();
    await SuccessConfirmationOverlay.show(
      context,
      amount: amount,
      title: _isReceivable ? 'Piutang Diterima' : 'Pembayaran Berhasil',
      subtitle: '${widget.item.title} - ${widget.item.counterparty}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final half = (item.remainingAmount / 2).roundToDouble();
    return SakuPage(
      title: switch (item.kind) {
        BillDebtKind.bill => 'Bayar Tagihan',
        BillDebtKind.debt => 'Bayar Hutang',
        BillDebtKind.receivable => 'Terima Piutang',
      },
      footer: PillButton(
        label: _isReceivable ? 'Konfirmasi Diterima' : 'Konfirmasi Pembayaran',
        expand: true,
        onPressed: _submit,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageIntro(
            assetPath: switch (item.kind) {
              BillDebtKind.bill => RupopiAssets.featTagihan,
              BillDebtKind.debt => RupopiAssets.featTransfer,
              BillDebtKind.receivable => RupopiAssets.featIsiSaldo,
            },
            title: item.title,
            subtitle:
                '${item.counterparty}, jatuh tempo '
                '${SakuFormatters.shortDate(item.dueDate)}',
          ),
          const SizedBox(height: 28),
          AmountField(
            controller: _amountCtrl,
            label: _isReceivable ? 'Nominal diterima' : 'Nominal dibayar',
            errorText: _amountError,
            helper:
                'Sisa ${SakuFormatters.rupiah(item.remainingAmount)}. '
                'Boleh dicicil.',
            presets: [
              if (half >= 1000) (label: 'Setengah', value: half),
              (label: 'Lunas', value: item.remainingAmount),
            ],
            onChanged: () => setState(() => _amountError = null),
          ),
          const SizedBox(height: 30),
          FieldLabel(_isReceivable ? 'Masuk ke dompet' : 'Bayar dari dompet'),
          WalletChoiceStrip(
            wallets: context.watch<FinanceProvider>().wallets,
            selectedId: _walletId,
            onSelected: (id) => setState(() => _walletId = id),
          ),
        ],
      ),
    );
  }
}

/// Mencatat tagihan rutin, hutang, atau piutang baru.
class BillDebtFormPage extends StatefulWidget {
  const BillDebtFormPage({super.key});

  static Future<void> open(BuildContext context) =>
      SakuPage.open<void>(context, (_) => const BillDebtFormPage());

  @override
  State<BillDebtFormPage> createState() => _BillDebtFormPageState();
}

class _BillDebtFormPageState extends State<BillDebtFormPage> {
  final _titleCtrl = TextEditingController();
  final _partyCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  BillDebtKind _kind = BillDebtKind.bill;
  bool _isRecurring = true;
  DateTime _dueDate = DateTime.now().add(const Duration(days: 7));
  String? _titleError;
  String? _amountError;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _partyCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDueDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate,
      firstDate: now.subtract(const Duration(days: 30)),
      lastDate: now.add(const Duration(days: 1095)),
    );
    if (picked != null && mounted) setState(() => _dueDate = picked);
  }

  Future<void> _submit() async {
    final amount = SakuFormatters.parseRupiahInput(_amountCtrl.text);
    final title = _titleCtrl.text.trim();
    final missingTitle = title.isEmpty;
    final missingAmount = amount <= 0;
    if (missingTitle || missingAmount) {
      setState(() {
        _titleError = missingTitle ? 'Judul perlu diisi' : null;
        _amountError = missingAmount ? 'Nominal perlu diisi' : null;
      });
      SakuToast.warning(
        context,
        title: missingTitle && missingAmount
            ? 'Lengkapi data terlebih dahulu'
            : missingTitle
            ? 'Judul perlu diisi'
            : 'Nominal perlu diisi',
        subtitle: missingTitle && missingAmount
            ? 'Judul dan nominal wajib diisi sebelum menyimpan.'
            : missingTitle
            ? 'Tulis judul tagihan, hutang, atau piutang.'
            : 'Masukkan nominal lebih dari Rp 0.',
      );
      return;
    }
    final party = _partyCtrl.text.trim();
    final finance = context.read<FinanceProvider>();
    final isSaved = await trySaving(
      context,
      () => finance.addBillDebt(
        kind: _kind,
        title: title,
        counterparty: party.isEmpty ? '-' : party,
        amount: amount,
        dueDate: _dueDate,
        isRecurring: _isRecurring,
      ),
    );
    if (!mounted || !isSaved) return;
    Navigator.of(context).pop();
    SakuToast.show(
      context,
      title: '$title Tercatat',
      subtitle: SakuFormatters.rupiah(amount),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isBill = _kind == BillDebtKind.bill;
    return SakuPage(
      title: switch (_kind) {
        BillDebtKind.bill => 'Tagihan Baru',
        BillDebtKind.debt => 'Hutang Baru',
        BillDebtKind.receivable => 'Piutang Baru',
      },
      header: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
        child: SegmentedPill<BillDebtKind>(
          selected: _kind,
          onChanged: (next) => setState(() {
            _kind = next;
            _isRecurring = next == BillDebtKind.bill;
          }),
          items: const [
            (value: BillDebtKind.bill, label: 'Tagihan'),
            (value: BillDebtKind.debt, label: 'Hutang'),
            (value: BillDebtKind.receivable, label: 'Piutang'),
          ],
        ),
      ),
      footer: PillButton(
        label: 'Simpan Catatan',
        expand: true,
        onPressed: _submit,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 12),
          AmountField(
            controller: _amountCtrl,
            label: switch (_kind) {
              BillDebtKind.bill => 'Nominal tagihan',
              BillDebtKind.debt => 'Nominal yang kamu pinjam',
              BillDebtKind.receivable => 'Nominal yang dipinjam orang lain',
            },
            errorText: _amountError,
            onChanged: () => setState(() => _amountError = null),
          ),
          const SizedBox(height: 28),
          FormGroup(
            children: [
              FormTextRow(
                icon: Icons.title_rounded,
                label: 'Judul',
                hint: isBill ? 'Listrik PLN, Kos...' : 'Patungan makan...',
                controller: _titleCtrl,
                errorText: _titleError,
                onChanged: () => setState(() => _titleError = null),
              ),
              FormTextRow(
                icon: Icons.person_outline_rounded,
                label: isBill ? 'Penyedia Layanan' : 'Nama Orang',
                hint: isBill
                    ? 'PLN, IndiHome, pemilik kos'
                    : 'Budi, Raka, Dina',
                controller: _partyCtrl,
                textCapitalization: TextCapitalization.words,
              ),
              FormValueRow(
                icon: Icons.event_rounded,
                label: 'Tanggal Jatuh Tempo',
                value: SakuFormatters.shortDate(_dueDate),
                onTap: _pickDueDate,
              ),
              if (isBill)
                FormSwitchRow(
                  icon: Icons.autorenew_rounded,
                  title: 'Tagihan rutin setiap bulan',
                  value: _isRecurring,
                  onChanged: (value) => setState(() => _isRecurring = value),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
