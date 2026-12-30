import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/calculator_math.dart';
import 'package:sakuflow/src/lib/formatters.dart';

import '../../data/category_catalog.dart';
import '../../data/cloud_sender.dart';
import '../../data/planned_purchase_model.dart';
import '../../data/transaction_model.dart';
import '../../data/wallet_model.dart';
import '../atoms/index.dart';
import '../molecules/index.dart';
import '../providers/finance_provider.dart';
import 'success_confirmation_overlay.dart';
import 'voice_expense_page.dart';

/// Halaman mencatat uang keluar, uang masuk (Isi Saldo), dan transfer.
///
/// Nominal, dompet, kategori, dan catatan ada di atas. Papan angka dan tombol
/// geser menempel di bawah supaya terjangkau ibu jari.
class TransactionCalculatorPage extends StatefulWidget {
  const TransactionCalculatorPage({
    super.key,
    this.initialType = TransactionType.expense,
    this.initialWalletId,
    this.initialDestinationWalletId,
    this.draft,
  });

  final TransactionType initialType;
  final String? initialWalletId;
  final String? initialDestinationWalletId;

  /// Barang dari Coba Dulu atau rencana belanja yang jadi dibeli.
  final ScannerPrefillDraft? draft;

  static Future<void> open(
    BuildContext context, {
    TransactionType initialType = TransactionType.expense,
    String? initialWalletId,
    String? initialDestinationWalletId,
    ScannerPrefillDraft? draft,
  }) => SakuPage.open<void>(
    context,
    (_) => TransactionCalculatorPage(
      initialType: initialType,
      initialWalletId: initialWalletId,
      initialDestinationWalletId: initialDestinationWalletId,
      draft: draft,
    ),
  );

  @override
  State<TransactionCalculatorPage> createState() =>
      _TransactionCalculatorPageState();
}

class _TransactionCalculatorPageState extends State<TransactionCalculatorPage> {
  late TransactionType _type;
  String? _walletId;
  String? _destWalletId;
  late String _categoryId;
  String _expression = '';
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _recipientCtrl = TextEditingController();
  final TextEditingController _discountCtrl = TextEditingController();
  bool _showDiscountInput = false;
  bool _saving = false;
  String? _formError;

  bool get _isExternalTransfer =>
      _type == TransactionType.transfer &&
      _destWalletId == WalletPickerPage.externalRecipientId;

  static const _quickPresets = [25000, 50000, 100000, 250000, 500000];

  @override
  void initState() {
    super.initState();
    _type = widget.initialType;
    _categoryId = _type == TransactionType.income ? 'salary' : 'food';
    final draft = widget.draft;
    if (draft == null) return;
    _titleCtrl.text = draft.title;
    _categoryId = draft.categoryId;
    final price = (draft.expectedPrice ?? 0).round();
    if (price > 0) _expression = '$price';
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final wallets = context.read<FinanceProvider>().wallets;
    if (_walletId == null && wallets.isNotEmpty) {
      _walletId = widget.initialWalletId ?? wallets.first.id;
    }
    _destWalletId ??= widget.initialDestinationWalletId;
    if (_destWalletId == null && wallets.isNotEmpty) {
      _destWalletId = wallets.length > 1
          ? wallets
                .firstWhere(
                  (w) => w.id != _walletId,
                  orElse: () => wallets.last,
                )
                .id
          : WalletPickerPage.externalRecipientId;
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _recipientCtrl.dispose();
    _discountCtrl.dispose();
    super.dispose();
  }

  double get _computedAmount => CalculatorMath.evaluate(_expression) ?? 0.0;

  void _handleKey(String key) {
    setState(() {
      _formError = null;
      if (const {'+', '−', '×', '÷'}.contains(key)) {
        if (_expression.isEmpty) return;
        final last = _expression[_expression.length - 1];
        if (const {'+', '−', '×', '÷'}.contains(last)) {
          _expression = _expression.substring(0, _expression.length - 1) + key;
        } else {
          _expression += key;
        }
        return;
      }

      if (key == '000') {
        if (_expression.isEmpty) return;
        if (_expression.length > 14) return;
        _expression += '000';
        return;
      }

      if (_expression.length > 16) return;
      _expression += key;
    });
  }

  void _handleBackspace() {
    if (_expression.isEmpty) return;
    setState(() {
      _expression = _expression.substring(0, _expression.length - 1);
    });
  }

  void _applyPreset(int value) {
    setState(() {
      _formError = null;
      _expression = value.toString();
    });
  }

  Future<void> _submit() async {
    final amount = _computedAmount;
    if (amount <= 0 || _walletId == null) {
      const msg = 'Nominal perlu diisi terlebih dahulu.';
      setState(() => _formError = msg);
      SakuToast.warning(
        context,
        title: 'Nominal perlu diisi',
        subtitle: 'Masukkan nominal lebih dari Rp 0 sebelum menyimpan.',
      );
      return;
    }

    final provider = context.read<FinanceProvider>();
    final wallet = provider.walletsById[_walletId];
    if (wallet?.isFrozen == true) {
      final msg = 'Dompet ${wallet!.name} sedang dibekukan. Aktifkan dulu.';
      setState(() => _formError = msg);
      SakuToast.warning(
        context,
        title: 'Dompet sedang dibekukan',
        subtitle: msg,
      );
      return;
    }

    if (_type == TransactionType.transfer &&
        !_isExternalTransfer &&
        (_destWalletId == null || _destWalletId == _walletId)) {
      const msg = 'Pilih tujuan transfer yang berbeda dari dompet sumber.';
      setState(() => _formError = msg);
      SakuToast.warning(
        context,
        title: 'Tujuan transfer perlu dipilih',
        subtitle: msg,
      );
      return;
    }

    setState(() {
      _formError = null;
      _saving = true;
    });
    try {
      final isExternal = _isExternalTransfer;
      final recipient = _recipientCtrl.text.trim();
      final destWallet = (!isExternal && _destWalletId != null)
          ? provider.walletsById[_destWalletId]
          : null;

      final String resolvedTitle;
      final String? resolvedMerchant;
      final String? resolvedNote;

      if (_type == TransactionType.transfer) {
        if (isExternal) {
          resolvedTitle = recipient.isEmpty
              ? 'Transfer ke Orang Lain'
              : 'Transfer ke $recipient';
          resolvedMerchant = recipient.isEmpty ? null : recipient;
          resolvedNote = _titleCtrl.text.trim().isEmpty
              ? null
              : _titleCtrl.text.trim();
        } else {
          final fallbackTitle = 'Transfer ke ${destWallet?.name ?? 'Dompet'}';
          resolvedTitle = _titleCtrl.text.trim().isEmpty
              ? fallbackTitle
              : _titleCtrl.text.trim();
          resolvedMerchant = null;
          resolvedNote = null;
        }
      } else {
        final defaultTitle = CategoryCatalog.byId(_categoryId).label;
        resolvedTitle = _titleCtrl.text.trim().isEmpty
            ? defaultTitle
            : _titleCtrl.text.trim();
        resolvedMerchant = null;
        resolvedNote = null;
      }

      final discountAmt = _type == TransactionType.expense
          ? SakuFormatters.parseRupiahInput(_discountCtrl.text)
          : 0.0;

      await provider.addTransaction(
        walletId: _walletId!,
        destinationWalletId: (_type == TransactionType.transfer && !isExternal)
            ? _destWalletId
            : null,
        title: resolvedTitle,
        merchant: resolvedMerchant,
        note: resolvedNote,
        categoryId: _type == TransactionType.transfer
            ? 'other_expense'
            : _categoryId,
        type: _type,
        amount: amount,
        discountAmount: discountAmt,
      );
      final plannedId = widget.draft?.plannedPurchaseId;
      if (plannedId != null && _type == TransactionType.expense) {
        try {
          await provider.markPlannedPurchaseStatus(
            plannedId,
            PlannedPurchaseStatus.bought,
          );
        } on SaveFailure {
          // Belanjanya sudah tercatat. Kalau dianggap gagal, ia bisa tercatat
          // dua kali.
        }
      }

      if (!mounted) return;
      Navigator.of(context).pop();
      final discountSuffix = discountAmt > 0
          ? ' - Hemat ${SakuFormatters.compactRupiah(discountAmt)}'
          : '';
      final destinationLabel = isExternal
          ? (recipient.isEmpty ? 'Orang Lain' : recipient)
          : (destWallet?.name ?? '');
      await SuccessConfirmationOverlay.show(
        context,
        amount: amount,
        isPositive: _type == TransactionType.transfer
            ? (isExternal ? false : null)
            : _type == TransactionType.income,
        title: _type == TransactionType.transfer
            ? (isExternal ? 'Transfer Keluar Tercatat' : 'Transfer Berhasil')
            : '${_type.label} Tercatat',
        subtitle: _type == TransactionType.transfer
            ? '${wallet?.name ?? ''} → $destinationLabel'
            : '$resolvedTitle - ${wallet?.name ?? ''}$discountSuffix',
      );
    } on SaveFailure catch (failure) {
      if (!mounted) return;
      setState(() => _formError = failure.message);
      SakuToast.warning(
        context,
        title: 'Belum tersimpan',
        subtitle: failure.message,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String get _title => switch (_type) {
    TransactionType.income => 'Isi Saldo',
    TransactionType.transfer => 'Transfer Saldo',
    _ => 'Catat Pengeluaran',
  };

  void _selectType(TransactionType next) {
    setState(() {
      _type = next;
      _categoryId = next == TransactionType.income ? 'salary' : 'food';
      if (next != TransactionType.expense) _showDiscountInput = false;
      _formError = null;
    });
  }

  void _selectSource(String? id) {
    final wallets = context.read<FinanceProvider>().wallets;
    setState(() {
      _walletId = id;
      if (_destWalletId != id) return;
      _destWalletId =
          wallets.where((w) => w.id != id).firstOrNull?.id ??
          WalletPickerPage.externalRecipientId;
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    final isTyping = MediaQuery.viewInsetsOf(context).bottom > 0;
    final screenHeight = MediaQuery.sizeOf(context).height;
    // Di layar rebah, papan angka ikut digulir supaya nominalnya terlihat.
    final isShort = screenHeight < 480;
    final keypad = CalculatorKeypad(
      keyHeight: screenHeight < 700 ? 40 : 48,
      onKeyTap: _handleKey,
      onBackspace: _handleBackspace,
      onClear: () => setState(() {
        _expression = '';
        _formError = null;
      }),
    );

    return SakuPage(
      title: _title,
      scrollable: false,
      trailing: RoundIconButton(
        icon: Icons.mic_none_rounded,
        label: 'Catat dengan suara',
        onTap: () =>
            VoiceExpensePage.replace(context, initialWalletId: _walletId),
      ),
      header: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
        child: SegmentedPill<TransactionType>(
          selected: _type,
          onChanged: _selectType,
          items: const [
            (value: TransactionType.expense, label: 'Pengeluaran'),
            (value: TransactionType.income, label: 'Pemasukan'),
            (value: TransactionType.transfer, label: 'Transfer'),
          ],
        ),
      ),
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Papan angka mengalah saat papan ketik HP sedang terbuka.
          if (!isTyping && !isShort) ...[
            keypad,
            const SizedBox(height: 10),
          ],
          FormValidationBanner(message: _formError),
          SlideToConfirmButton(
            label: switch (_type) {
              TransactionType.expense => 'Geser untuk catat',
              TransactionType.income => 'Geser untuk isi saldo',
              TransactionType.transfer => 'Geser untuk transfer',
              TransactionType.savings => 'Geser untuk setor',
            },
            isLoading: _saving,
            onConfirmed: _submit,
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildAmount(),
                  if (_type != TransactionType.transfer)
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: CategoryChoiceStrip(
                        categories: _type == TransactionType.income
                            ? CategoryCatalog.incomeCategories
                            : CategoryCatalog.expenseCategories,
                        selectedId: _categoryId,
                        onSelected: (id) => setState(() => _categoryId = id),
                      ),
                    ),
                  const SizedBox(height: 14),
                  _buildDetails(provider),
                  if (isShort && !isTyping) ...[
                    const SizedBox(height: 14),
                    keypad,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAmount() {
    final hasOperator = CalculatorMath.hasOperator(_expression);
    final display = _expression.isEmpty
        ? '0'
        : hasOperator
        ? SakuFormatters.formatCalculatorExpression(_expression)
        : SakuFormatters.formatPlainNumber(_computedAmount);

    return Column(
      children: [
        SizedBox(
          height: 56,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                const Text(
                  'Rp',
                  style: TextStyle(
                    color: SakuColors.inkMuted,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 7),
                Text(
                  display,
                  style: TextStyle(
                    color: _expression.isEmpty
                        ? SakuColors.inkMuted.withValues(alpha: 0.42)
                        : SakuColors.ink,
                    fontSize: 44,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1.5,
                    height: 1.1,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (hasOperator)
          ChoicePill(
            label: '= ${SakuFormatters.rupiah(_computedAmount)}',
            selected: true,
            onTap: () => setState(() {
              _expression = _computedAmount.round().toString();
            }),
          )
        else
          EdgeStrip(
            children: [
              for (final preset in _quickPresets)
                ChoicePill(
                  label: SakuFormatters.compactRupiah(preset.toDouble()),
                  selected: _computedAmount.round() == preset,
                  onTap: () => _applyPreset(preset),
                ),
            ],
          ),
      ],
    );
  }

  Widget _buildDetails(FinanceProvider provider) {
    final wallets = provider.recordWallets;
    final source = provider.walletsById[_walletId];
    final destination = provider.walletsById[_destWalletId];
    final isTransfer = _type == TransactionType.transfer;

    return FormGroup(
      children: [
        _WalletRow(
          label: switch (_type) {
            TransactionType.income => 'Masuk ke',
            TransactionType.transfer => 'Dari',
            _ => 'Dari dompet',
          },
          wallet: source,
          onTap: () => WalletPickerPage.open(
            context,
            title: isTransfer ? 'Dompet Sumber' : 'Pilih Dompet',
            wallets: wallets,
            selectedId: _walletId,
            onSelected: _selectSource,
          ),
        ),
        if (isTransfer)
          _WalletRow(
            label: 'Ke',
            wallet: destination,
            externalName: _isExternalTransfer ? 'Orang Lain' : null,
            onTap: () => WalletPickerPage.open(
              context,
              title: 'Tujuan Transfer',
              wallets: wallets,
              selectedId: _destWalletId,
              includeExternalOption: true,
              excludeWalletId: _walletId,
              onSelected: (id) => setState(() => _destWalletId = id),
            ),
          ),
        if (_isExternalTransfer)
          _InlineTextRow(
            icon: Icons.person_outline_rounded,
            controller: _recipientCtrl,
            hint: 'Nama penerima (opsional)',
            textCapitalization: TextCapitalization.words,
          ),
        _InlineTextRow(
          icon: Icons.notes_rounded,
          controller: _titleCtrl,
          hint: switch (_type) {
            TransactionType.transfer => 'Catatan transfer',
            TransactionType.income => 'Sumber dana (opsional)',
            _ => 'Catatan / nama toko',
          },
          trailing: _type != TransactionType.expense
              ? null
              : TextButton(
                  style: TextButton.styleFrom(
                    backgroundColor: _showDiscountInput
                        ? SakuColors.pastelMint
                        : SakuColors.softSurface,
                    foregroundColor: _showDiscountInput
                        ? SakuColors.positive
                        : SakuColors.inkSecondary,
                    padding: const EdgeInsets.symmetric(horizontal: 13),
                    minimumSize: const Size(0, 34),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () =>
                      setState(() => _showDiscountInput = !_showDiscountInput),
                  child: const Text(
                    'Voucher',
                    style: TextStyle(fontSize: 12.5),
                  ),
                ),
        ),
        if (_type == TransactionType.expense && _showDiscountInput)
          _InlineTextRow(
            icon: Icons.sell_outlined,
            controller: _discountCtrl,
            hint: '0',
            prefix: 'Hemat Rp',
            isCurrency: true,
          ),
      ],
    );
  }
}

/// Baris dompet: nama di kiri, saldo di kanan, ketuk untuk mengganti.
class _WalletRow extends StatelessWidget {
  const _WalletRow({
    required this.label,
    required this.wallet,
    required this.onTap,
    this.externalName,
  });

  final String label;
  final WalletModel? wallet;
  final String? externalName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final wallet = this.wallet;
    return Semantics(
      button: true,
      hint: 'Ganti dompet',
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 7, 12, 7),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 38),
            child: Row(
              children: [
                SizedBox(
                  width: 19,
                  child: externalName != null
                      ? const Icon(
                          Icons.person_outline_rounded,
                          size: 19,
                          color: SakuColors.inkMuted,
                        )
                      : Center(
                          child: Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color:
                                  wallet?.theme.accentColor ??
                                  SakuColors.border,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                ),
                const SizedBox(width: 15),
                Expanded(
                  flex: 2,
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: SakuColors.inkMuted,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        externalName ?? wallet?.name ?? 'Pilih dompet',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: SakuColors.ink,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (wallet != null)
                        Text(
                          wallet.balanceLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: SakuColors.inkMuted,
                            fontSize: 12,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: SakuColors.inkMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Baris isian satu garis, tanpa label, supaya hemat tempat di atas papan
/// angka.
class _InlineTextRow extends StatelessWidget {
  const _InlineTextRow({
    required this.icon,
    required this.controller,
    required this.hint,
    this.prefix,
    this.trailing,
    this.isCurrency = false,
    this.textCapitalization = TextCapitalization.sentences,
  });

  final IconData icon;
  final TextEditingController controller;
  final String hint;
  final String? prefix;
  final Widget? trailing;
  final bool isCurrency;
  final TextCapitalization textCapitalization;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 10, 0),
      child: Row(
        children: [
          Icon(icon, size: 19, color: SakuColors.inkMuted),
          const SizedBox(width: 15),
          if (prefix != null) ...[
            Text(
              prefix!,
              style: const TextStyle(
                color: SakuColors.inkMuted,
                fontSize: 14.5,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(width: 6),
          ],
          Expanded(
            child: TextField(
              controller: controller,
              textCapitalization: isCurrency
                  ? TextCapitalization.none
                  : textCapitalization,
              keyboardType: isCurrency
                  ? const TextInputType.numberWithOptions(decimal: false)
                  : null,
              inputFormatters: isCurrency
                  ? const [RupiahInputFormatter()]
                  : null,
              cursorColor: SakuColors.rupiDeep,
              style: const TextStyle(
                color: SakuColors.ink,
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
              ),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: const TextStyle(
                  color: SakuColors.inkMuted,
                  fontWeight: FontWeight.w400,
                ),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 15),
                border: InputBorder.none,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
