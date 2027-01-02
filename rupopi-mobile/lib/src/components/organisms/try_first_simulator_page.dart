import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart' show ImageSource;
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_platform.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/finance_planner_engine.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/price_screenshot_parser.dart';
import 'package:sakuflow/src/lib/purchase_verdict.dart';
import 'package:sakuflow/src/lib/product_analytics.dart';
import 'package:sakuflow/src/lib/receipt_ocr_service.dart';

import '../../data/category_catalog.dart';
import '../../data/planned_purchase_model.dart';
import '../../data/savings_goal_model.dart';
import '../atoms/index.dart';
import '../molecules/index.dart';
import '../providers/finance_provider.dart';
import 'replan_recovery_page.dart';
import 'savings_goal_pages.dart';
import 'share_verdict_page.dart';
import 'wallet_setup_pages.dart';

/// Hasil membaca screenshot: null kalau pengguna batal memilih gambar.
typedef ScreenshotPriceReader = Future<({ScreenshotPrice? found})?> Function();

/// Minimalist "Coba Dulu" purchase simulator:
/// Clean safe-to-spend strip, single grouped hairline input card, Rupi's
/// shareable verdict, optional cheaper-price comparison, and direct handoff to
/// Tinjau Nanti / AI Scan Struk / Susun Ulang.
///
/// Harga bisa dibaca dari screenshot keranjang, dan pengguna yang belum punya
/// dompet cukup mengetik sisa uangnya untuk langsung mendapat putusan.
class TryFirstSimulatorPage extends StatefulWidget {
  const TryFirstSimulatorPage({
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

  static Future<void> open(
    BuildContext context, {
    required VoidCallback onContinueToScan,
    String? initialTitle,
    double? initialPrice,
    String? initialCategoryId,
  }) => SakuPage.open<void>(
    context,
    (_) => TryFirstSimulatorPage(
      onContinueToScan: onContinueToScan,
      initialTitle: initialTitle,
      initialPrice: initialPrice,
      initialCategoryId: initialCategoryId,
    ),
  );

  @override
  State<TryFirstSimulatorPage> createState() => _TryFirstSimulatorPageState();
}

class _TryFirstSimulatorPageState extends State<TryFirstSimulatorPage> {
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
    ProductAnalytics.instance.log(
      ProductEvent.purchaseSimulationCompleted(
        outcome: AnalyticsOutcome.success,
      ),
    );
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
    // Tanpa dompet atau tanpa satu pun saldo, sisa uang diketik di sini saja
    // dan tidak disimpan.
    final isQuickCheck =
        provider.activeWallets.isEmpty || summary.hasNoBalance;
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

    final itemFields = FormGroup(
      children: [
        FormTextRow(
          icon: Icons.shopping_bag_outlined,
          label: 'Nama Barang',
          hint: 'Sepatu, kopi, headset...',
          controller: _titleCtrl,
          onChanged: () => setState(() {}),
        ),
        if (isQuickCheck)
          FormTextRow(
            icon: Icons.account_balance_wallet_outlined,
            label: 'Sisa Uangmu Sekarang',
            hint: '1.500.000',
            controller: _quickBalanceCtrl,
            isCurrency: true,
            onChanged: () => setState(() {}),
          ),
      ],
    );

    return SakuPage(
      title: 'Coba Dulu',
      trailing: _AllowanceDateButton(
        date: summary.nextAllowanceDate,
        onTap: () => _pickAllowanceDate(provider),
      ),
      footer: itemPrice > 0
          ? _buildActions(provider, summary, sim, itemPrice)
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          AmountField(
            controller: _priceCtrl,
            label: 'Harga barang',
            helper: isQuickCheck
                ? 'Isi harganya, Rupi bantu putuskan.'
                : 'Sisa amanmu ${summary.isIncomplete ? 'sementara ' : ''}'
                      '${SakuFormatters.rupiah(summary.safeToSpend)} '
                      'untuk ${summary.daysUntilAllowance} hari',
            onChanged: () => setState(() {}),
          ),
          if (!AppPlatform.isWeb) ...[
            const SizedBox(height: 14),
            Center(
              child: _ScreenshotButton(
                busy: _readingScreenshot,
                onTap: _fillFromScreenshot,
              ),
            ),
          ],
          const SizedBox(height: 26),
          // Tanpa dompet, putusannya baru bisa keluar setelah sisa uangnya
          // diisi, jadi isiannya harus lebih dulu terlihat.
          if (isQuickCheck) ...[itemFields, const SizedBox(height: 18)],
          if (itemPrice > 0) ...[
            if (canJudge)
              PurchaseVerdictCard(
                advice: advice,
                nextAllowanceDate: summary.nextAllowanceDate,
                onShare: () => ShareVerdictPage.open(
                  context,
                  advice: advice,
                  itemTitle: _titleCtrl.text,
                  itemPrice: itemPrice,
                ),
              )
            else
              const _AskBalanceHint(),
            IncompleteBalanceNote(
              margin: const EdgeInsets.only(top: 12),
              unfilled: summary.unfilledWallets,
              onTap: () => WalletBalancesPage.open(context),
            ),
            ..._buildAlternative(
              sim,
              canSuggest: canJudge && advice.verdict == PurchaseVerdict.cariMurah,
            ),
            const SizedBox(height: 22),
          ],
          if (!isQuickCheck) ...[itemFields, const SizedBox(height: 24)],
          const FieldLabel('Kategori'),
          CategoryChoiceStrip(
            categories: CategoryCatalog.expenseCategories
                .where((c) => c.id != 'savings_out')
                .toList(),
            selectedId: _categoryId,
            onSelected: (id) => setState(() => _categoryId = id),
          ),
          if (!isQuickCheck) ...[
            const SizedBox(height: 26),
            const FieldLabel('Hitungan sisa aman'),
            _SafeToSpendBreakdown(summary: summary),
          ],
        ],
      ),
    );
  }

  /// Pembanding dengan barang serupa yang lebih murah.
  List<Widget> _buildAlternative(
    TryFirstSimulation sim, {
    required bool canSuggest,
  }) {
    final suggested = sim.suggestedAlternativePrice;
    return [
      const SizedBox(height: 6),
      Row(
        children: [
          TextButton.icon(
            onPressed: () =>
                setState(() => _showAlternative = !_showAlternative),
            style: TextButton.styleFrom(
              foregroundColor: SakuColors.inkSecondary,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              minimumSize: const Size(44, 44),
            ),
            icon: Icon(
              _showAlternative
                  ? Icons.keyboard_arrow_up_rounded
                  : Icons.compare_arrows_rounded,
              size: 18,
            ),
            label: Text(
              _showAlternative ? 'Sembunyikan' : 'Bandingkan alternatif',
              style: const TextStyle(fontSize: 13),
            ),
          ),
          const Spacer(),
          if (canSuggest)
            ChoicePill(
              label: 'Coba ${SakuFormatters.compactRupiah(suggested)}',
              selected: false,
              onTap: () {
                HapticFeedback.selectionClick();
                _altPriceCtrl.text = SakuFormatters.formatPlainNumber(suggested);
                setState(() => _showAlternative = true);
              },
            ),
        ],
      ),
      if (_showAlternative) ...[
        const SizedBox(height: 6),
        FormGroup(
          children: [
            FormTextRow(
              icon: Icons.sell_outlined,
              label: 'Harga alternatif',
              hint: suggested > 0
                  ? SakuFormatters.formatPlainNumber(suggested)
                  : '65.000',
              controller: _altPriceCtrl,
              isCurrency: true,
              onChanged: () => setState(() {}),
            ),
          ],
        ),
        if (sim.alternativePrice != null) ...[
          const SizedBox(height: 10),
          Text(
            sim.isAlternativeAffordable
                ? 'Opsi ${SakuFormatters.compactRupiah(sim.alternativePrice!)} '
                      'menyisakan ${SakuFormatters.rupiah(sim.remainingIfAlternative!)}'
                : 'Masih kurang '
                      '${SakuFormatters.rupiah(-sim.remainingIfAlternative!)}',
            style: TextStyle(
              color: sim.isAlternativeAffordable
                  ? SakuColors.positive
                  : SakuColors.danger,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ],
    ];
  }

  /// Langkah berikutnya, menempel di bawah begitu harganya terisi.
  Widget _buildActions(
    FinanceProvider provider,
    SafeToSpendSummary summary,
    TryFirstSimulation sim,
    double itemPrice,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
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
                    final isSaved = await trySaving(
                      context,
                      () => provider.savePlannedPurchase(
                        title: itemTitle,
                        categoryId: _categoryId,
                        price: itemPrice,
                        alternativePrice: sim.alternativePrice,
                        reviewDate: summary.nextAllowanceDate,
                        note: sim.isAffordable
                            ? 'Disimpan dari Coba Dulu'
                            : 'Kurang ${SakuFormatters.rupiah(sim.shortfall)}',
                      ),
                    );
                    if (!isSaved || !context.mounted) return;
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
                    final chosenPrice = sim.alternativePrice ?? itemPrice;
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
                    backgroundColor: SakuColors.inkFill,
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
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          height: 46,
          child: TextButton.icon(
            onPressed: () async {
              final itemTitle = _titleCtrl.text.trim().isEmpty
                  ? 'Wishlist Belanja'
                  : _titleCtrl.text.trim();
              final messengerContext = context;
              ({
                PlannedPurchaseModel wishlist,
                SavingsGoalModel goal,
              })? savedResult;
              final isSaved = await trySaving(messengerContext, () async {
                savedResult = await provider.saveWishlistAndStartSaving(
                  title: itemTitle,
                  categoryId: _categoryId,
                  price: itemPrice,
                  alternativePrice: sim.alternativePrice,
                  reviewDate: summary.nextAllowanceDate,
                  note: sim.isAffordable
                      ? 'Wishlist Coba Dulu · sedang ditabung'
                      : 'Wishlist Coba Dulu · kurang ${SakuFormatters.rupiah(sim.shortfall)}',
                );
              });
              final result = savedResult;
              if (!isSaved || result == null || !context.mounted) return;
              SakuToast.show(
                context,
                title: 'Wishlist Masuk ke Tabungan',
                subtitle:
                    'Target "${result.goal.title}" siap ditabung bareng Rupi',
                icon: Icons.savings_rounded,
              );
              await SakuPage.replace(
                context,
                (_) => SavingsGoalPage(goal: result.goal),
              );
            },
            style: TextButton.styleFrom(
              backgroundColor: SakuColors.rupiSoft,
              foregroundColor: SakuColors.ink,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            icon: const Icon(
              Icons.savings_outlined,
              size: 17,
              color: SakuColors.rupiDeep,
            ),
            label: const Text(
              'Nabung untuk Wishlist',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
            ),
          ),
        ),
        if (provider.activeWallets.isNotEmpty && !sim.isAffordable)
          SizedBox(
            width: double.infinity,
            height: 44,
            child: TextButton.icon(
              onPressed: () {
                ReplanRecoveryPage.replace(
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
    );
  }
}

class _AllowanceDateButton extends StatelessWidget {
  const _AllowanceDateButton({required this.date, required this.onTap});

  final DateTime date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Ubah tanggal kiriman',
      child: TextButton.icon(
        onPressed: onTap,
        style: TextButton.styleFrom(
          foregroundColor: SakuColors.ink,
          backgroundColor: SakuColors.softSurface,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          minimumSize: const Size(44, 36),
        ),
        icon: const Icon(Icons.event_rounded, size: 15),
        label: Text(
          SakuFormatters.dayMonth(date),
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class _ScreenshotButton extends StatelessWidget {
  const _ScreenshotButton({required this.busy, required this.onTap});

  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Baca harga dari screenshot',
      child: BouncyTap(
        onTap: busy ? null : onTap,
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 15),
          decoration: BoxDecoration(
            color: SakuColors.rupiSoft,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (busy)
                const SizedBox(
                  width: 17,
                  height: 17,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: SakuColors.rupiDeep,
                  ),
                )
              else
                const Icon(
                  Icons.image_search_rounded,
                  size: 17,
                  color: SakuColors.rupiDeep,
                ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  busy ? 'Membaca harga' : 'Ambil dari screenshot',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: SakuColors.ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Saldo dikurangi titipan, tagihan, dan budget yang masih harus dipenuhi.
class _SafeToSpendBreakdown extends StatelessWidget {
  const _SafeToSpendBreakdown({required this.summary});

  final SafeToSpendSummary summary;

  @override
  Widget build(BuildContext context) {
    String minus(double amount) => '-${SakuFormatters.rupiah(amount)}';
    return FormGroup(
      indent: 16,
      children: [
        DetailRow(
          label: summary.isIncomplete
              ? 'Saldo ${summary.countedWallets} dari '
                    '${summary.countedWallets + summary.unfilledWallets} dompet'
              : 'Saldo semua dompet',
          value: SakuFormatters.rupiah(summary.totalWalletBalance),
        ),
        if (summary.totalEntrustedHeld > 0)
          DetailRow(
            label: 'Uang titipan',
            value: minus(summary.totalEntrustedHeld),
          ),
        if (summary.upcomingBillsDue > 0)
          DetailRow(
            label: 'Tagihan yang akan datang',
            value: minus(summary.upcomingBillsDue),
          ),
        if (summary.remainingBudgetNeed > 0)
          DetailRow(
            label: 'Sisa budget bulan ini',
            value: minus(summary.remainingBudgetNeed),
          ),
        DetailRow(
          label: summary.isIncomplete ? 'Sisa aman sementara' : 'Sisa aman',
          value: SakuFormatters.rupiah(summary.safeToSpend),
          valueColor: summary.isIncomplete
              ? SakuColors.ink
              : summary.isDeficit
              ? SakuColors.danger
              : SakuColors.positive,
        ),
      ],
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
