import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/calculator_math.dart';
import 'package:sakuflow/src/lib/formatters.dart';

import '../../data/category_catalog.dart';
import '../../data/transaction_model.dart';
import '../../data/wallet_model.dart';
import '../atoms/index.dart';
import '../molecules/index.dart';
import '../providers/finance_provider.dart';
import 'success_confirmation_overlay.dart';
import 'voice_expense_sheet.dart';

/// Minimalist, airy transaction entry sheet for Pengeluaran (Catat),
/// Pemasukan (Isi Saldo), and Transfer with an open hero nominal display,
/// compact inline wallet picker, single hairline note/voucher bar, and clean
/// arithmetic keypad.
class TransactionCalculatorSheet extends StatefulWidget {
  const TransactionCalculatorSheet({
    super.key,
    this.initialType = TransactionType.expense,
    this.initialWalletId,
  });

  final TransactionType initialType;
  final String? initialWalletId;

  static Future<void> show(
    BuildContext context, {
    TransactionType initialType = TransactionType.expense,
    String? initialWalletId,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SakuColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => TransactionCalculatorSheet(
        initialType: initialType,
        initialWalletId: initialWalletId,
      ),
    );
  }

  @override
  State<TransactionCalculatorSheet> createState() =>
      _TransactionCalculatorSheetState();
}

class _TransactionCalculatorSheetState
    extends State<TransactionCalculatorSheet> {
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
      _destWalletId == WalletPickerSheet.externalRecipientId;

  static const _quickPresets = [25000, 50000, 100000, 250000, 500000];

  @override
  void initState() {
    super.initState();
    _type = widget.initialType;
    _categoryId = _type == TransactionType.income ? 'salary' : 'food';
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final wallets = context.read<FinanceProvider>().wallets;
    if (_walletId == null && wallets.isNotEmpty) {
      _walletId = widget.initialWalletId ?? wallets.first.id;
    }
    if (_destWalletId == null && wallets.isNotEmpty) {
      _destWalletId = wallets.length > 1
          ? wallets
              .firstWhere((w) => w.id != _walletId, orElse: () => wallets.last)
              .id
          : WalletPickerSheet.externalRecipientId;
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
          resolvedNote =
              _titleCtrl.text.trim().isEmpty ? null : _titleCtrl.text.trim();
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
        destinationWalletId:
            (_type == TransactionType.transfer && !isExternal)
                ? _destWalletId
                : null,
        title: resolvedTitle,
        merchant: resolvedMerchant,
        note: resolvedNote,
        categoryId:
            _type == TransactionType.transfer ? 'other_expense' : _categoryId,
        type: _type,
        amount: amount,
        discountAmount: discountAmt,
      );

      if (!mounted) return;
      final nav = Navigator.of(context);
      nav.pop();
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
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    final wallets = provider.wallets;
    final selectedWallet =
        _walletId != null ? provider.walletsById[_walletId] : null;
    final categories = _type == TransactionType.income
        ? CategoryCatalog.incomeCategories
        : CategoryCatalog.expenseCategories;

    final hasOp = CalculatorMath.hasOperator(_expression);
    final displayNumber = _expression.isEmpty
        ? '0'
        : hasOp
            ? SakuFormatters.formatCalculatorExpression(_expression)
            : SakuFormatters.formatPlainNumber(_computedAmount);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          18,
          10,
          18,
          14 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SheetHandle(),
              Row(
                children: [
                  Expanded(
                    child: SegmentedPill<TransactionType>(
                      selected: _type,
                      onChanged: (next) {
                        setState(() {
                          _type = next;
                          _categoryId =
                              next == TransactionType.income ? 'salary' : 'food';
                          if (next != TransactionType.expense) {
                            _showDiscountInput = false;
                          }
                        });
                      },
                      items: const [
                        (value: TransactionType.expense, label: 'Pengeluaran'),
                        (value: TransactionType.income, label: 'Pemasukan'),
                        (value: TransactionType.transfer, label: 'Transfer'),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Tooltip(
                    message: 'Catat dengan suara',
                    child: BouncyTap(
                      onTap: () {
                        final nav = Navigator.of(context);
                        final walletId = _walletId;
                        nav.pop();
                        VoiceExpenseSheet.show(
                          nav.context,
                          initialWalletId: walletId,
                        );
                      },
                      scaleDown: 0.9,
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: SakuColors.softSurface,
                          shape: BoxShape.circle,
                          border: Border.all(color: SakuColors.border),
                        ),
                        child: const Icon(
                          Icons.mic_none_rounded,
                          size: 20,
                          color: SakuColors.ink,
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              // Open minimalist Hero Nominal (no boxed container)
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 16, 6, 12),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        const Text(
                          'Rp',
                          style: TextStyle(
                            color: SakuColors.inkMuted,
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            displayNumber,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: _expression.isEmpty
                                  ? SakuColors.inkMuted.withValues(alpha: 0.42)
                                  : SakuColors.ink,
                              fontSize: 38,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -1.2,
                              height: 1.05,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                        Container(
                          width: 2.2,
                          height: 28,
                          margin: const EdgeInsets.only(left: 4),
                          decoration: BoxDecoration(
                            color: SakuColors.limeDeep,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (hasOp)
                      GestureDetector(
                        onTap: () => setState(() {
                          _expression = _computedAmount.round().toString();
                        }),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: SakuColors.lime,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '= ${SakuFormatters.rupiah(_computedAmount)}',
                            style: const TextStyle(
                              color: SakuColors.ink,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      )
                    else
                      _buildCompactWalletRow(wallets, selectedWallet),
                  ],
                ),
              ),

              // Slim hairline preset strip
              SizedBox(
                height: 31,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _quickPresets.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 6),
                  itemBuilder: (_, idx) {
                    final preset = _quickPresets[idx];
                    final isSel = _computedAmount.round() == preset && !hasOp;
                    return GestureDetector(
                      onTap: () => _applyPreset(preset),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: isSel ? SakuColors.ink : SakuColors.surface,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: isSel ? SakuColors.ink : SakuColors.border,
                          ),
                        ),
                        child: Text(
                          SakuFormatters.compactRupiah(preset.toDouble()),
                          style: TextStyle(
                            color: isSel ? Colors.white : SakuColors.inkSecondary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),

              if (_type != TransactionType.transfer) ...[
                const SizedBox(height: 9),
                SizedBox(
                  height: 34,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: categories.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 6),
                    itemBuilder: (_, idx) {
                      final cat = categories[idx];
                      final isSel = cat.id == _categoryId;
                      return GestureDetector(
                        onTap: () => setState(() => _categoryId = cat.id),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isSel ? SakuColors.ink : SakuColors.surface,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: isSel ? SakuColors.ink : SakuColors.border,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            cat.label,
                            style: TextStyle(
                              color: isSel ? Colors.white : SakuColors.ink,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
              const SizedBox(height: 9),

              // Single clean hairline detail bar (Recipient / Note / Voucher)
              Container(
                decoration: BoxDecoration(
                  color: SakuColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: SakuColors.border),
                ),
                child: Column(
                  children: [
                    if (_isExternalTransfer) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.person_outline_rounded,
                              size: 17,
                              color: SakuColors.cardBlueDeep,
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: TextField(
                                controller: _recipientCtrl,
                                textCapitalization: TextCapitalization.words,
                                style: const TextStyle(
                                  color: SakuColors.ink,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                                decoration: const InputDecoration(
                                  hintText: 'Nama penerima (opsional)',
                                  hintStyle: TextStyle(
                                    color: SakuColors.inkMuted,
                                    fontWeight: FontWeight.w400,
                                  ),
                                  isDense: true,
                                  contentPadding: EdgeInsets.symmetric(
                                    vertical: 9,
                                  ),
                                  border: InputBorder.none,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 1, color: SakuColors.border),
                    ],
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.notes_rounded,
                            size: 17,
                            color: SakuColors.inkMuted,
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: TextField(
                              controller: _titleCtrl,
                              style: const TextStyle(
                                color: SakuColors.ink,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                              decoration: InputDecoration(
                                hintText: _type == TransactionType.transfer
                                    ? 'Catatan transfer'
                                    : _type == TransactionType.income
                                        ? 'Sumber dana (opsional)'
                                        : 'Catatan / nama toko',
                                hintStyle: const TextStyle(
                                  color: SakuColors.inkMuted,
                                  fontWeight: FontWeight.w400,
                                ),
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  vertical: 9,
                                ),
                                border: InputBorder.none,
                              ),
                            ),
                          ),
                          if (_type == TransactionType.expense) ...[
                            const SizedBox(width: 6),
                            GestureDetector(
                              onTap: () => setState(
                                () => _showDiscountInput = !_showDiscountInput,
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: _showDiscountInput
                                      ? SakuColors.pastelMint
                                      : SakuColors.softSurface,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  'Voucher',
                                  style: TextStyle(
                                    color: _showDiscountInput
                                        ? SakuColors.positive
                                        : SakuColors.inkSecondary,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (_type == TransactionType.expense &&
                        _showDiscountInput) ...[
                      const Divider(height: 1, color: SakuColors.border),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.local_offer_outlined,
                              size: 16,
                              color: SakuColors.positive,
                            ),
                            const SizedBox(width: 9),
                            const Text(
                              'Hemat Rp',
                              style: TextStyle(
                                color: SakuColors.inkMuted,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: TextField(
                                controller: _discountCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: false,
                                ),
                                inputFormatters: <TextInputFormatter>[
                                  RupiahInputFormatter(),
                                ],
                                style: const TextStyle(
                                  color: SakuColors.positive,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                ),
                                decoration: const InputDecoration(
                                  hintText: '0',
                                  hintStyle: TextStyle(
                                    color: SakuColors.inkMuted,
                                  ),
                                  isDense: true,
                                  contentPadding: EdgeInsets.symmetric(
                                    vertical: 8,
                                  ),
                                  border: InputBorder.none,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),

              CalculatorKeypad(
                onKeyTap: _handleKey,
                onBackspace: _handleBackspace,
                onClear: () => setState(() {
                  _expression = '';
                  _formError = null;
                }),
              ),
              const SizedBox(height: 10),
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
        ),
      ),
    );
  }

  Widget _buildCompactWalletRow(
    List<WalletModel> wallets,
    WalletModel? selectedWallet,
  ) {
    if (_type == TransactionType.transfer) {
      return Row(
        children: [
          Expanded(
            child: _CompactWalletPicker(
              title: 'Dompet Sumber',
              selectedId: _walletId,
              wallets: wallets,
              isExpanded: true,
              onChanged: (id) => setState(() {
                _walletId = id;
                if (_destWalletId == id) {
                  final others = wallets.where((w) => w.id != id).toList();
                  _destWalletId = others.isNotEmpty
                      ? others.first.id
                      : WalletPickerSheet.externalRecipientId;
                }
              }),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 6),
            child: Icon(
              Icons.arrow_forward_rounded,
              size: 15,
              color: SakuColors.inkMuted,
            ),
          ),
          Expanded(
            child: _CompactWalletPicker(
              title: 'Tujuan Transfer',
              selectedId: _destWalletId,
              wallets: wallets,
              excludeWalletId: _walletId,
              includeExternalOption: true,
              isExpanded: true,
              onChanged: (id) => setState(() => _destWalletId = id),
            ),
          ),
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: _CompactWalletPicker(
            selectedId: _walletId,
            wallets: wallets,
            showBalanceHint: selectedWallet != null,
            onChanged: (id) => setState(() => _walletId = id),
          ),
        ),
      ],
    );
  }
}

class _CompactWalletPicker extends StatelessWidget {
  const _CompactWalletPicker({
    required this.selectedId,
    required this.wallets,
    required this.onChanged,
    this.title = 'Pilih Dompet',
    this.showBalanceHint = false,
    this.isExpanded = false,
    this.includeExternalOption = false,
    this.excludeWalletId,
  });

  final String? selectedId;
  final List<WalletModel> wallets;
  final ValueChanged<String?> onChanged;
  final String title;
  final bool showBalanceHint;
  final bool isExpanded;
  final bool includeExternalOption;
  final String? excludeWalletId;

  @override
  Widget build(BuildContext context) {
    if (wallets.isEmpty) return const SizedBox.shrink();
    final isExternal = includeExternalOption &&
        selectedId == WalletPickerSheet.externalRecipientId;
    final active = isExternal
        ? null
        : wallets.firstWhere(
            (w) => w.id == selectedId,
            orElse: () => wallets.first,
          );
    final label = isExternal
        ? 'Orang Lain'
        : showBalanceHint
            ? '${active!.name} (${SakuFormatters.compactRupiah(active.balance)})'
            : active!.name;

    return BouncyTap(
      scaleDown: 0.96,
      onTap: () => WalletPickerSheet.show(
        context,
        title: title,
        wallets: wallets,
        selectedId: isExternal
            ? WalletPickerSheet.externalRecipientId
            : active?.id,
        includeExternalOption: includeExternalOption,
        excludeWalletId: excludeWalletId,
        onSelected: onChanged,
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: SakuColors.softSurface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: SakuColors.border.withValues(alpha: 0.7),
            width: 0.8,
          ),
        ),
        child: Row(
          mainAxisSize: isExpanded ? MainAxisSize.max : MainAxisSize.min,
          children: [
            if (isExternal)
              const Icon(
                Icons.person_outline_rounded,
                size: 13,
                color: SakuColors.cardBlueDeep,
              )
            else
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: active!.theme.accentColor,
                  shape: BoxShape.circle,
                ),
              ),
            const SizedBox(width: 6),
            Flexible(
              fit: isExpanded ? FlexFit.tight : FlexFit.loose,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: SakuColors.ink,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 3),
            const Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 15,
              color: SakuColors.inkMuted,
            ),
          ],
        ),
      ),
    );
  }
}
