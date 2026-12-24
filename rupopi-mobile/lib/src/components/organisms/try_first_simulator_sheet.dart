import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart' show ImageSource;
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/finance_planner_engine.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/price_screenshot_parser.dart';
import 'package:sakuflow/src/lib/purchase_verdict.dart';
import 'package:sakuflow/src/lib/receipt_ocr_service.dart';
import 'package:sakuflow/src/lib/rupopi_assets.dart';

import '../../data/category_catalog.dart';
import '../atoms/index.dart';
import '../molecules/purchase_verdict_card.dart';
import '../providers/finance_provider.dart';
import 'replan_recovery_sheet.dart';
import 'share_verdict_sheet.dart';

/// Hasil membaca screenshot: null kalau pengguna batal memilih gambar.
typedef ScreenshotPriceReader = Future<({ScreenshotPrice? found})?> Function();

/// Minimalist "Coba Dulu" purchase simulator:
/// Clean safe-to-spend strip, single grouped hairline input card, Rupi's
/// shareable verdict, optional cheaper-price comparison, and direct handoff to
/// Tinjau Nanti / AI Scan Struk / Susun Ulang.
///
/// Harga bisa dibaca dari screenshot keranjang, dan pengguna yang belum punya
/// dompet cukup mengetik sisa uangnya untuk langsung mendapat putusan.
class TryFirstSimulatorSheet extends StatefulWidget {
  const TryFirstSimulatorSheet({
    super.key,
    required this.onContinueToScan,
    this.initialTitle,
    this.initialPrice,
    this.initialCategoryId,
    this.readScreenshot,
  });

  final VoidCallback onContinueToScan;
  final String? initialTitle;
  final double? initialPrice;
  final String? initialCategoryId;

  /// Pengganti pembaca screenshot untuk pengujian.
  final ScreenshotPriceReader? readScreenshot;

  static Future<void> show(
    BuildContext context, {
    required VoidCallback onContinueToScan,
    String? initialTitle,
    double? initialPrice,
    String? initialCategoryId,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SakuColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => TryFirstSimulatorSheet(
        onContinueToScan: onContinueToScan,
        initialTitle: initialTitle,
        initialPrice: initialPrice,
        initialCategoryId: initialCategoryId,
      ),
    );
  }

  @override
  State<TryFirstSimulatorSheet> createState() => _TryFirstSimulatorSheetState();
}

class _TryFirstSimulatorSheetState extends State<TryFirstSimulatorSheet> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _altPriceCtrl;
  late final TextEditingController _quickBalanceCtrl;
  late String _categoryId;
  bool _showAlternative = false;
  bool _readingScreenshot = false;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.initialTitle ?? '');
    _priceCtrl = TextEditingController(
      text: (widget.initialPrice != null && widget.initialPrice! > 0)
          ? SakuFormatters.formatPlainNumber(widget.initialPrice!)
          : '',
    );
    _altPriceCtrl = TextEditingController();
    _quickBalanceCtrl = TextEditingController();
    _categoryId = widget.initialCategoryId ?? 'shopping';
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _priceCtrl.dispose();
    _altPriceCtrl.dispose();
    _quickBalanceCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickAllowanceDate(FinanceProvider provider) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: provider.nextAllowanceDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 180)),
    );
    if (picked != null) {
      await provider.setNextAllowanceDate(picked);
    }
  }

  static Future<({ScreenshotPrice? found})?> _readFromGallery() async {
    final service = ReceiptOcrService();
    final path = await service.pickImagePath(ImageSource.gallery);
    if (path == null) return null;
    return (found: await service.readPriceFromImage(path));
  }

  Future<void> _fillFromScreenshot() async {
    if (_readingScreenshot) return;
    setState(() => _readingScreenshot = true);
    ({ScreenshotPrice? found})? result;
    try {
      result = await (widget.readScreenshot ?? _readFromGallery)();
    } catch (_) {
      result = (found: null);
    }
    if (!mounted) return;
    setState(() => _readingScreenshot = false);
    if (result == null) return;

    final found = result.found;
    if (found == null) {
      SakuToast.show(
        context,
        title: 'Harganya belum terbaca',
        subtitle: 'Ketik manual dulu, ya',
        icon: Icons.image_not_supported_outlined,
        isWarning: true,
      );
      return;
    }

    HapticFeedback.selectionClick();
    final formatted = SakuFormatters.formatPlainNumber(found.price);
    setState(() {
      _priceCtrl.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
      if (_titleCtrl.text.trim().isEmpty) {
        _titleCtrl.text =
            found.title ?? (found.isCartTotal ? 'isi keranjang' : '');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    final summary = provider.safeToSpendSummary;
    // Tanpa dompet, sisa uang diketik di sini saja dan tidak disimpan.
    final isQuickCheck = provider.activeWallets.isEmpty;
    final quickBalance = isQuickCheck
        ? SakuFormatters.parseRupiahInput(_quickBalanceCtrl.text)
        : 0.0;
    final canJudge = !isQuickCheck || quickBalance > 0;
    final itemPrice = SakuFormatters.parseRupiahInput(_priceCtrl.text);
    final rawAlt = SakuFormatters.parseRupiahInput(_altPriceCtrl.text);
    final sim = FinancePlannerEngine.simulatePurchase(
      safeToSpend: summary.safeToSpend + quickBalance,
      itemPrice: itemPrice,
      alternativePrice: rawAlt > 0 ? rawAlt : null,
    );

    final advice = PurchaseAdvice.from(
      simulation: sim,
      daysUntilAllowance: summary.daysUntilAllowance,
      itemTitle: _titleCtrl.text,
    );

    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final hasDeductions = summary.totalEntrustedHeld > 0 ||
        summary.upcomingBillsDue > 0 ||
        summary.remainingBudgetNeed > 0;
    final categories = CategoryCatalog.expenseCategories
        .where((c) => c.id != 'savings_out')
        .toList();

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 10, 20, 20 + bottomInset),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SheetHandle(),
              // Clean Header with Rupopi IP icon + compact date pill
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.asset(
                      RupopiAssets.featCobaDulu,
                      width: 38,
                      height: 38,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 11),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Coba Dulu',
                          style: TextStyle(
                            color: SakuColors.ink,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                          ),
                        ),
                        Text(
                          'Cek aman sebelum belanja',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: SakuColors.inkMuted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Tooltip(
                    message: 'Ubah tanggal kiriman',
                    child: GestureDetector(
                      onTap: () => _pickAllowanceDate(provider),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: SakuColors.softSurface,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              SakuFormatters.shortDate(
                                summary.nextAllowanceDate,
                              ),
                              style: const TextStyle(
                                color: SakuColors.ink,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 2),
                            const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 15,
                              color: SakuColors.inkMuted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Compact Safe-to-Spend Summary Strip
              if (!isQuickCheck) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: SakuColors.subtleSurface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: SakuColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Sisa Aman (${summary.daysUntilAllowance} hari)',
                              style: const TextStyle(
                                color: SakuColors.inkMuted,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: summary.isDeficit
                                  ? SakuColors.pastelPeach
                                  : SakuColors.pastelMint,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              summary.isDeficit ? 'Ketat' : 'Aman',
                              style: TextStyle(
                                color: summary.isDeficit
                                    ? SakuColors.danger
                                    : SakuColors.positive,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        SakuFormatters.rupiah(summary.safeToSpend),
                        style: TextStyle(
                          color: summary.isDeficit
                              ? SakuColors.danger
                              : SakuColors.ink,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.7,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      if (hasDeductions) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            if (summary.totalEntrustedHeld > 0)
                              _CompactTag(
                                label:
                                    'Titipan ${SakuFormatters.compactRupiah(summary.totalEntrustedHeld)}',
                              ),
                            if (summary.upcomingBillsDue > 0)
                              _CompactTag(
                                label:
                                    'Tagihan ${SakuFormatters.compactRupiah(summary.upcomingBillsDue)}',
                              ),
                            if (summary.remainingBudgetNeed > 0)
                              _CompactTag(
                                label:
                                    'Budget ${SakuFormatters.compactRupiah(summary.remainingBudgetNeed)}',
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // Single Clean Hairline Grouped Input Card
              Container(
                decoration: BoxDecoration(
                  color: SakuColors.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: SakuColors.border),
                ),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.sell_outlined,
                            size: 17,
                            color: SakuColors.inkMuted,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Harga Barang',
                                  style: TextStyle(
                                    color: SakuColors.inkMuted,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Row(
                                  children: [
                                    const Text(
                                      'Rp ',
                                      style: TextStyle(
                                        color: SakuColors.inkMuted,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Expanded(
                                      child: TextField(
                                        controller: _priceCtrl,
                                        keyboardType:
                                            const TextInputType.numberWithOptions(
                                          decimal: false,
                                        ),
                                        inputFormatters: <TextInputFormatter>[
                                          RupiahInputFormatter(),
                                        ],
                                        onChanged: (_) => setState(() {}),
                                        style: const TextStyle(
                                          color: SakuColors.ink,
                                          fontSize: 18,
                                          fontWeight: FontWeight.w800,
                                          fontFeatures: [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                        decoration: const InputDecoration(
                                          hintText: '120.000',
                                          hintStyle: TextStyle(
                                            color: SakuColors.inkMuted,
                                            fontWeight: FontWeight.w500,
                                          ),
                                          isDense: true,
                                          contentPadding: EdgeInsets.zero,
                                          border: InputBorder.none,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          _ScreenshotButton(
                            busy: _readingScreenshot,
                            compact: itemPrice > 0,
                            onTap: _fillFromScreenshot,
                          ),
                        ],
                      ),
                    ),
                    const Divider(
                      height: 1,
                      indent: 43,
                      color: SakuColors.border,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.shopping_bag_outlined,
                            size: 17,
                            color: SakuColors.inkMuted,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Nama Barang',
                                  style: TextStyle(
                                    color: SakuColors.inkMuted,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                TextField(
                                  controller: _titleCtrl,
                                  onChanged: (_) => setState(() {}),
                                  style: const TextStyle(
                                    color: SakuColors.ink,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  decoration: const InputDecoration(
                                    hintText: 'Sepatu, kopi, headset...',
                                    hintStyle: TextStyle(
                                      color: SakuColors.inkMuted,
                                      fontWeight: FontWeight.w400,
                                    ),
                                    isDense: true,
                                    contentPadding: EdgeInsets.zero,
                                    border: InputBorder.none,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (isQuickCheck) ...[
                      const Divider(
                        height: 1,
                        indent: 43,
                        color: SakuColors.border,
                      ),
                      _QuickBalanceField(
                        controller: _quickBalanceCtrl,
                        onChanged: () => setState(() {}),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),

              // Compact horizontal categories
              SizedBox(
                height: 32,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: categories.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 6),
                  itemBuilder: (_, idx) {
                    final cat = categories[idx];
                    final isSel = cat.id == _categoryId;
                    return GestureDetector(
                      onTap: () => setState(() => _categoryId = cat.id),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: isSel ? SakuColors.ink : SakuColors.surface,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: isSel ? SakuColors.ink : SakuColors.border,
                          ),
                        ),
                        child: Text(
                          cat.label,
                          style: TextStyle(
                            color: isSel ? Colors.white : SakuColors.ink,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),

              if (itemPrice > 0) ...[
                const SizedBox(height: 14),
                // Putusan Rupi, bisa dibagikan sebagai gambar
                if (canJudge)
                  PurchaseVerdictCard(
                    advice: advice,
                    nextAllowanceDate: summary.nextAllowanceDate,
                    onShare: () => ShareVerdictSheet.show(
                      context,
                      advice: advice,
                      itemTitle: _titleCtrl.text,
                      itemPrice: itemPrice,
                    ),
                  )
                else
                  const _AskBalanceHint(),
                const SizedBox(height: 10),

                // Compact Alternative Price toggle / comparator
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(
                          () => _showAlternative = !_showAlternative,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _showAlternative
                                  ? Icons.keyboard_arrow_up_rounded
                                  : Icons.compare_arrows_rounded,
                              size: 15,
                              color: SakuColors.inkSecondary,
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                _showAlternative
                                    ? 'Sembunyikan'
                                    : 'Bandingkan alternatif',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: SakuColors.inkSecondary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (canJudge &&
                        advice.verdict == PurchaseVerdict.cariMurah) ...[
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          final formatted = SakuFormatters.formatPlainNumber(
                            sim.suggestedAlternativePrice,
                          );
                          _altPriceCtrl.value = TextEditingValue(
                            text: formatted,
                            selection: TextSelection.collapsed(
                              offset: formatted.length,
                            ),
                          );
                          setState(() => _showAlternative = true);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: SakuColors.lime,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'Coba ${SakuFormatters.compactRupiah(sim.suggestedAlternativePrice)}',
                            style: const TextStyle(
                              color: SakuColors.ink,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (_showAlternative) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: SakuColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: SakuColors.border),
                    ),
                    child: Row(
                      children: [
                        const Text(
                          'Alternatif Rp',
                          style: TextStyle(
                            color: SakuColors.inkMuted,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _altPriceCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: false,
                            ),
                            inputFormatters: <TextInputFormatter>[
                              RupiahInputFormatter(),
                            ],
                            onChanged: (_) => setState(() {}),
                            style: const TextStyle(
                              color: SakuColors.ink,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                            decoration: InputDecoration(
                              hintText: sim.suggestedAlternativePrice > 0
                                  ? SakuFormatters.formatPlainNumber(
                                      sim.suggestedAlternativePrice,
                                    )
                                  : '65.000',
                              hintStyle: const TextStyle(
                                color: SakuColors.inkMuted,
                              ),
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (sim.alternativePrice != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      sim.isAlternativeAffordable
                          ? 'Opsi ${SakuFormatters.compactRupiah(sim.alternativePrice!)} menyisakan ${SakuFormatters.rupiah(sim.remainingIfAlternative!)}'
                          : 'Masih kurang ${SakuFormatters.rupiah(-sim.remainingIfAlternative!)}',
                      style: TextStyle(
                        color: sim.isAlternativeAffordable
                            ? SakuColors.positive
                            : SakuColors.danger,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: 16),

                // Minimalist Action Row
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: OutlinedButton(
                          onPressed: () async {
                            final itemTitle = _titleCtrl.text.trim().isEmpty
                                ? 'Rencana Belanja'
                                : _titleCtrl.text.trim();
                            await provider.savePlannedPurchase(
                              title: itemTitle,
                              categoryId: _categoryId,
                              price: itemPrice,
                              alternativePrice: sim.alternativePrice,
                              reviewDate: summary.nextAllowanceDate,
                              note: sim.isAffordable
                                  ? 'Disimpan dari Coba Dulu'
                                  : 'Kurang ${SakuFormatters.rupiah(sim.shortfall)}',
                            );
                            if (!context.mounted) return;
                            Navigator.of(context).pop();
                            SakuToast.show(
                              context,
                              title: 'Disimpan untuk Ditinjau',
                              subtitle:
                                  '$itemTitle - ${SakuFormatters.shortDate(summary.nextAllowanceDate)}',
                              icon: Icons.bookmark_added_rounded,
                            );
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: SakuColors.ink,
                            side: const BorderSide(color: SakuColors.border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                          child: const Text(
                            'Tinjau Nanti',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            final chosenPrice =
                                sim.alternativePrice ?? itemPrice;
                            provider.setScannerDraft(
                              ScannerPrefillDraft(
                                title: _titleCtrl.text.trim(),
                                categoryId: _categoryId,
                                expectedPrice: chosenPrice,
                              ),
                            );
                            Navigator.of(context).pop();
                            widget.onContinueToScan();
                          },
                          icon: const Icon(
                            Icons.document_scanner_outlined,
                            size: 16,
                            color: SakuColors.lime,
                          ),
                          label: const Text(
                            'Scan Struk',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: SakuColors.ink,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (!isQuickCheck && !sim.isAffordable) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: TextButton.icon(
                      onPressed: () {
                        Navigator.of(context).pop();
                        ReplanRecoverySheet.show(
                          context,
                          initialUnexpectedExpense: itemPrice,
                        );
                      },
                      icon: const Icon(
                        Icons.tune_rounded,
                        size: 16,
                        color: SakuColors.ink,
                      ),
                      label: const Text(
                        'Susun Ulang Rencana',
                        style: TextStyle(
                          color: SakuColors.ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ScreenshotButton extends StatelessWidget {
  const _ScreenshotButton({
    required this.busy,
    required this.compact,
    required this.onTap,
  });

  final bool busy;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Baca harga dari screenshot',
      child: BouncyTap(
        onTap: busy ? null : onTap,
        child: AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          child: Container(
            height: 34,
            constraints: const BoxConstraints(minWidth: 34),
            padding: EdgeInsets.symmetric(horizontal: compact ? 9 : 11),
            decoration: BoxDecoration(
              color: SakuColors.limeSoft,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (busy)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: SakuColors.limeDeep,
                    ),
                  )
                else
                  const Icon(
                    Icons.image_search_rounded,
                    size: 16,
                    color: SakuColors.limeDeep,
                  ),
                if (!compact) ...[
                  const SizedBox(width: 6),
                  const Text(
                    'Screenshot',
                    style: TextStyle(
                      color: SakuColors.ink,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Isian sisa uang untuk pengguna yang belum menambahkan dompet.
class _QuickBalanceField extends StatelessWidget {
  const _QuickBalanceField({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          const Icon(
            Icons.account_balance_wallet_outlined,
            size: 17,
            color: SakuColors.inkMuted,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Sisa Uangmu Sekarang',
                  style: TextStyle(
                    color: SakuColors.inkMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    const Text(
                      'Rp ',
                      style: TextStyle(
                        color: SakuColors.inkMuted,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Expanded(
                      child: TextField(
                        controller: controller,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: false,
                        ),
                        inputFormatters: <TextInputFormatter>[
                          RupiahInputFormatter(),
                        ],
                        onChanged: (_) => onChanged(),
                        style: const TextStyle(
                          color: SakuColors.ink,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                        decoration: const InputDecoration(
                          hintText: '1.500.000',
                          hintStyle: TextStyle(
                            color: SakuColors.inkMuted,
                            fontWeight: FontWeight.w500,
                          ),
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                const Text(
                  'Hanya untuk cek ini, tidak disimpan',
                  style: TextStyle(
                    color: SakuColors.inkMuted,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AskBalanceHint extends StatelessWidget {
  const _AskBalanceHint();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: SakuColors.softSurface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: const Text(
        'Isi sisa uangmu di atas, nanti Rupi yang jawab.',
        style: TextStyle(
          color: SakuColors.inkSecondary,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _CompactTag extends StatelessWidget {
  const _CompactTag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: SakuColors.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: SakuColors.border),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: SakuColors.inkSecondary,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
