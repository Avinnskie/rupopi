import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/finance_planner_engine.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/rupopi_assets.dart';

import '../../data/category_catalog.dart';
import '../atoms/index.dart';
import '../providers/finance_provider.dart';
import 'success_confirmation_overlay.dart';

/// Minimalist "Susun Ulang" plan-recovery sheet:
/// Clean hairline trigger card (kiriman mundur + biaya mendadak), concise
/// live impact status, optional budget sliders, and single-line savings pause
/// toggles so users preview the exact effect before saving.
class ReplanRecoverySheet extends StatefulWidget {
  const ReplanRecoverySheet({
    super.key,
    this.initialDelayDays = 0,
    this.initialUnexpectedExpense = 0,
  });

  final int initialDelayDays;
  final double initialUnexpectedExpense;

  static Future<void> show(
    BuildContext context, {
    int initialDelayDays = 0,
    double initialUnexpectedExpense = 0,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SakuColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => ReplanRecoverySheet(
        initialDelayDays: initialDelayDays,
        initialUnexpectedExpense: initialUnexpectedExpense,
      ),
    );
  }

  @override
  State<ReplanRecoverySheet> createState() => _ReplanRecoverySheetState();
}

class _ReplanRecoverySheetState extends State<ReplanRecoverySheet> {
  late int _delayDays;
  late final TextEditingController _unexpectedCtrl;
  final Map<String, double> _budgetTrims = {};
  final Set<String> _pausedGoalIds = {};

  @override
  void initState() {
    super.initState();
    _delayDays = widget.initialDelayDays;
    _unexpectedCtrl = TextEditingController(
      text: widget.initialUnexpectedExpense > 0
          ? SakuFormatters.formatPlainNumber(widget.initialUnexpectedExpense)
          : '',
    );
  }

  @override
  void dispose() {
    _unexpectedCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    final baseSummary = provider.safeToSpendSummary;
    final budgets = provider.currentMonthBudgets;
    final spendByCat = provider.currentMonthSpendByCategory;
    final goals =
        provider.savingsGoals.where((g) => !g.isCompleted).toList();
    final unexpectedExpense =
        SakuFormatters.parseRupiahInput(_unexpectedCtrl.text);

    final preview = FinancePlannerEngine.computeReplanPreview(
      baseSummary: baseSummary,
      billsDebts: provider.billsDebts,
      currentMonthBudgets: budgets,
      currentMonthSpendByCategory: spendByCat,
      savingsGoals: goals,
      delayDays: _delayDays,
      unexpectedExpense: unexpectedExpense,
      budgetTrimById: _budgetTrims,
      pausedSavingsGoalIds: _pausedGoalIds,
    );

    final trimmableBudgets = budgets.where((b) {
      final spent = spendByCat[b.categoryId] ?? 0;
      return (b.limitAmount - spent - 10000) >= 10000;
    }).toList();

    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final maxSheetHeight = MediaQuery.sizeOf(context).height * 0.88;
    final hasAnyAdjustment = _delayDays > 0 ||
        _budgetTrims.values.any((v) => v > 0) ||
        _pausedGoalIds.isNotEmpty;
    final hasAnyInput = hasAnyAdjustment || unexpectedExpense > 0;
    final statusColor =
        preview.isRecovered ? SakuColors.positive : SakuColors.danger;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxSheetHeight),
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.only(bottom: bottomInset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Fixed Top Handle & Minimalist Header
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SheetHandle(),
                    Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(11),
                          child: Image.asset(
                            RupopiAssets.featSusunUlang,
                            width: 34,
                            height: 34,
                            fit: BoxFit.cover,
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Susun Ulang',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: SakuColors.ink,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.35,
                                ),
                              ),
                              Text(
                                'Simulasi penyesuaian sebelum disimpan',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: SakuColors.inkMuted,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (hasAnyInput) ...[
                          const SizedBox(width: 8),
                          BouncyTap(
                            scaleDown: 0.94,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() {
                                _delayDays = 0;
                                _unexpectedCtrl.clear();
                                _budgetTrims.clear();
                                _pausedGoalIds.clear();
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: SakuColors.softSurface,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Text(
                                'Reset',
                                style: TextStyle(
                                  color: SakuColors.inkSecondary,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ] else ...[
                          const SizedBox(width: 8),
                          BouncyTap(
                            scaleDown: 0.9,
                            onTap: () => Navigator.of(context).pop(),
                            child: Container(
                              width: 32,
                              height: 32,
                              decoration: const BoxDecoration(
                                color: SakuColors.softSurface,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.close_rounded,
                                size: 17,
                                color: SakuColors.inkSecondary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),

              // Scrollable Clean Editorial Body
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Open Minimalist Live Impact Hero (no heavy boxed alert banner)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 15,
                        ),
                        decoration: BoxDecoration(
                          color: SakuColors.subtleSurface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: SakuColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 3.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: statusColor.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 6,
                                          height: 6,
                                          decoration: BoxDecoration(
                                            color: statusColor,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: 5),
                                        Flexible(
                                          child: Text(
                                            preview.isRecovered
                                                ? 'Rencana Aman'
                                                : 'Perlu Penyesuaian',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: statusColor,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                if (preview.totalRelief > 0)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: SakuColors.limeSoft,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      '+${SakuFormatters.compactRupiah(preview.totalRelief)}',
                                      style: const TextStyle(
                                        color: SakuColors.ink,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  )
                                else if (_delayDays > 0)
                                  Text(
                                    SakuFormatters.shortDate(
                                      preview.newAllowanceDate,
                                    ),
                                    style: const TextStyle(
                                      color: SakuColors.inkMuted,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                preview.isRecovered
                                    ? '+${SakuFormatters.rupiah(preview.afterBalance)}'
                                    : '-${SakuFormatters.rupiah(preview.remainingShortfall)}',
                                style: TextStyle(
                                  color: statusColor,
                                  fontSize: 27,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.8,
                                  height: 1.08,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                            if (preview.firstImpacted != null &&
                                !preview.isRecovered) ...[
                              const SizedBox(height: 6),
                              Text(
                                'Terdampak: ${preview.firstImpacted!.title} (${SakuFormatters.compactRupiah(preview.firstImpacted!.requiredAmount)})',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: SakuColors.inkSecondary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Grouped Hairline Condition Card (Kiriman mundur + Biaya mendadak)
                      Container(
                        decoration: BoxDecoration(
                          color: SakuColors.surface,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: SakuColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Text(
                                        'Kiriman mundur',
                                        style: TextStyle(
                                          color: SakuColors.inkSecondary,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          SakuFormatters.shortDate(
                                            preview.newAllowanceDate,
                                          ),
                                          textAlign: TextAlign.right,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: SakuColors.inkMuted,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 9),
                                  Container(
                                    padding: const EdgeInsets.all(3),
                                    decoration: BoxDecoration(
                                      color: SakuColors.softSurface,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Row(
                                      children: [0, 3, 5, 7].map((days) {
                                        final isSel = _delayDays == days;
                                        return Expanded(
                                          child: GestureDetector(
                                            onTap: () {
                                              HapticFeedback.selectionClick();
                                              setState(() => _delayDays = days);
                                            },
                                            behavior: HitTestBehavior.opaque,
                                            child: AnimatedContainer(
                                              duration: const Duration(
                                                milliseconds: 160,
                                              ),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                vertical: 7,
                                              ),
                                              alignment: Alignment.center,
                                              decoration: BoxDecoration(
                                                color: isSel
                                                    ? SakuColors.ink
                                                    : Colors.transparent,
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                              child: Text(
                                                days == 0
                                                    ? 'Tepat'
                                                    : '+${days}h',
                                                style: TextStyle(
                                                  color: isSel
                                                      ? Colors.white
                                                      : SakuColors.inkSecondary,
                                                  fontSize: 12,
                                                  fontWeight: isSel
                                                      ? FontWeight.w700
                                                      : FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Divider(
                              height: 1,
                              indent: 14,
                              endIndent: 14,
                              color: SakuColors.border,
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              child: Row(
                                children: [
                                  const Text(
                                    'Biaya mendadak',
                                    style: TextStyle(
                                      color: SakuColors.inkSecondary,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: TextField(
                                      controller: _unexpectedCtrl,
                                      textAlign: TextAlign.right,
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
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                      decoration: const InputDecoration(
                                        prefixText: 'Rp ',
                                        prefixStyle: TextStyle(
                                          color: SakuColors.inkMuted,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                        hintText: '0',
                                        hintStyle: TextStyle(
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
                          ],
                        ),
                      ),

                      // Clean Dotless Budget Trim Sliders
                      if (trimmableBudgets.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        const Padding(
                          padding: EdgeInsets.only(left: 2, bottom: 7),
                          child: Text(
                            'Kurangi budget',
                            style: TextStyle(
                              color: SakuColors.inkMuted,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Container(
                          decoration: BoxDecoration(
                            color: SakuColors.surface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: SakuColors.border),
                          ),
                          child: Column(
                            children: [
                              for (var i = 0;
                                  i < trimmableBudgets.length;
                                  i++) ...[
                                Builder(
                                  builder: (_) {
                                    final b = trimmableBudgets[i];
                                    final cat =
                                        CategoryCatalog.byId(b.categoryId);
                                    final spent = spendByCat[b.categoryId] ?? 0;
                                    final maxTrim = (b.limitAmount -
                                            spent -
                                            10000)
                                        .clamp(0.0, b.limitAmount);
                                    final currentTrim = (_budgetTrims[b.id] ??
                                            0)
                                        .clamp(0.0, maxTrim);
                                    return Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        14,
                                        12,
                                        14,
                                        6,
                                      ),
                                      child: Column(
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  cat.label,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    color: SakuColors.ink,
                                                    fontSize: 13.5,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                currentTrim > 0
                                                    ? '-${SakuFormatters.compactRupiah(currentTrim)}'
                                                    : 'Sisa ${SakuFormatters.compactRupiah(maxTrim)}',
                                                style: TextStyle(
                                                  color: currentTrim > 0
                                                      ? SakuColors.positive
                                                      : SakuColors.inkMuted,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                  fontFeatures: const [
                                                    FontFeature.tabularFigures(),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 2),
                                          SliderTheme(
                                            data: SliderTheme.of(context)
                                                .copyWith(
                                              trackHeight: 4,
                                              tickMarkShape: SliderTickMarkShape
                                                  .noTickMark,
                                              thumbShape:
                                                  const RoundSliderThumbShape(
                                                enabledThumbRadius: 7.5,
                                                elevation: 1,
                                              ),
                                              overlayShape:
                                                  const RoundSliderOverlayShape(
                                                overlayRadius: 15,
                                              ),
                                            ),
                                            child: Slider(
                                              value: currentTrim,
                                              min: 0,
                                              max: maxTrim,
                                              activeColor: SakuColors.ink,
                                              inactiveColor:
                                                  SakuColors.softSurface,
                                              onChanged: (v) {
                                                final rounded =
                                                    ((v / 5000).round() *
                                                            5000.0)
                                                        .clamp(0.0, maxTrim);
                                                setState(
                                                  () => _budgetTrims[b.id] =
                                                      rounded,
                                                );
                                              },
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                                if (i < trimmableBudgets.length - 1)
                                  const Divider(
                                    height: 1,
                                    indent: 14,
                                    endIndent: 14,
                                    color: SakuColors.border,
                                  ),
                              ],
                            ],
                          ),
                        ),
                      ],

                      // Minimalist Savings Pause Toggles
                      if (goals.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        const Padding(
                          padding: EdgeInsets.only(left: 2, right: 2, bottom: 7),
                          child: Row(
                            children: [
                              Text(
                                'Jeda tabungan',
                                style: TextStyle(
                                  color: SakuColors.inkMuted,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Target tetap utuh',
                                  textAlign: TextAlign.right,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: SakuColors.inkMuted,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          decoration: BoxDecoration(
                            color: SakuColors.surface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: SakuColors.border),
                          ),
                          child: Column(
                            children: [
                              for (var i = 0; i < goals.length; i++) ...[
                                Builder(
                                  builder: (_) {
                                    final g = goals[i];
                                    final monthly =
                                        g.suggestedMonthlyDeposit ?? 0;
                                    final isPaused =
                                        _pausedGoalIds.contains(g.id);
                                    return InkWell(
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        setState(() {
                                          if (isPaused) {
                                            _pausedGoalIds.remove(g.id);
                                          } else {
                                            _pausedGoalIds.add(g.id);
                                          }
                                        });
                                      },
                                      borderRadius: BorderRadius.circular(18),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 12,
                                        ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                g.title,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color: SakuColors.ink,
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                            if (monthly > 0) ...[
                                              const SizedBox(width: 8),
                                              Text(
                                                '+${SakuFormatters.compactRupiah(monthly)}',
                                                style: TextStyle(
                                                  color: isPaused
                                                      ? SakuColors.positive
                                                      : SakuColors.inkMuted,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                  fontFeatures: const [
                                                    FontFeature.tabularFigures(),
                                                  ],
                                                ),
                                              ),
                                            ],
                                            const SizedBox(width: 10),
                                            AnimatedContainer(
                                              duration: const Duration(
                                                milliseconds: 160,
                                              ),
                                              width: 22,
                                              height: 22,
                                              decoration: BoxDecoration(
                                                color: isPaused
                                                    ? SakuColors.ink
                                                    : Colors.transparent,
                                                shape: BoxShape.circle,
                                                border: Border.all(
                                                  color: isPaused
                                                      ? SakuColors.ink
                                                      : SakuColors.border,
                                                  width: 1.6,
                                                ),
                                              ),
                                              child: isPaused
                                                  ? const Icon(
                                                      Icons.check_rounded,
                                                      size: 14,
                                                      color: SakuColors.lime,
                                                    )
                                                  : null,
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                                if (i < goals.length - 1)
                                  const Divider(
                                    height: 1,
                                    indent: 14,
                                    endIndent: 14,
                                    color: SakuColors.border,
                                  ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              // Sticky Clean Footer CTA
              Container(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                decoration: const BoxDecoration(
                  color: SakuColors.surface,
                  border: Border(top: BorderSide(color: SakuColors.border)),
                ),
                child: SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () async {
                      if (!hasAnyAdjustment) {
                        Navigator.of(context).pop();
                        return;
                      }
                      await provider.applyReplanAdjustments(
                        delayDays: _delayDays,
                        budgetTrimById: _budgetTrims,
                      );
                      if (!context.mounted) return;
                      Navigator.of(context).pop();
                      await SuccessConfirmationOverlay.show(
                        context,
                        amount: preview.totalRelief > 0
                            ? preview.totalRelief
                            : preview.afterBalance.abs(),
                        title: 'Rencana Disusun Ulang',
                        subtitle: _delayDays > 0
                            ? 'Kiriman disesuaikan ke ${SakuFormatters.shortDate(preview.newAllowanceDate)}'
                            : 'Budget bulanan berhasil disesuaikan',
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: hasAnyAdjustment
                          ? SakuColors.ink
                          : SakuColors.softSurface,
                      foregroundColor:
                          hasAnyAdjustment ? Colors.white : SakuColors.ink,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    child: Text(
                      hasAnyAdjustment ? 'Simpan Perubahan' : 'Tutup',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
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
