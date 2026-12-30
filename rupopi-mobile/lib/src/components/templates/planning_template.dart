import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_platform.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/finance_planner_engine.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/rupopi_assets.dart';

import '../../data/category_catalog.dart';
import '../../data/planned_purchase_model.dart';
import '../atoms/index.dart';
import '../molecules/incomplete_balance_note.dart';
import '../organisms/index.dart';

enum PlanningTab { savings, budgets, bills, entrusted }

class PlanningTemplate extends StatelessWidget {
  const PlanningTemplate({
    super.key,
    required this.activeTab,
    required this.onTabChanged,
    required this.totalSavingsCollected,
    required this.totalSavingsTarget,
    required this.safeToSpendSummary,
    required this.plannedPurchases,
    this.tabAlertCounts = const {},
    required this.onPickAllowanceDate,
    required this.onTryFirstTap,
    required this.onReplanTap,
    required this.onFillBalancesTap,
    required this.onScanPlannedPurchase,
    required this.onDeletePlannedPurchase,
  });

  final PlanningTab activeTab;
  final ValueChanged<PlanningTab> onTabChanged;
  final double totalSavingsCollected;
  final double totalSavingsTarget;
  final SafeToSpendSummary safeToSpendSummary;
  final List<PlannedPurchaseModel> plannedPurchases;
  final Map<PlanningTab, int> tabAlertCounts;
  final VoidCallback onPickAllowanceDate;
  final VoidCallback onTryFirstTap;
  final VoidCallback onReplanTap;
  final VoidCallback onFillBalancesTap;
  final ValueChanged<PlannedPurchaseModel> onScanPlannedPurchase;
  final ValueChanged<String> onDeletePlannedPurchase;

  @override
  Widget build(BuildContext context) {
    return AmbientGlowBackground(
      child: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, viewport) {
            final minContentHeight =
                (viewport.maxHeight - 130).clamp(0.0, double.infinity);
            return Align(
              alignment: Alignment.topCenter,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 118),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: double.infinity,
                    minHeight: minContentHeight,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.start,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
              // Ultra-clean minimalist header (alerts live inside each tab)
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Perencanaan',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: SakuColors.ink,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.6,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  BouncyTap(
                    onTap: onPickAllowanceDate,
                    scaleDown: 0.95,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: SakuColors.surface,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: SakuColors.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.calendar_today_outlined,
                            size: 12,
                            color: SakuColors.inkSecondary,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            SakuFormatters.shortDate(
                              safeToSpendSummary.nextAllowanceDate,
                            ),
                            style: const TextStyle(
                              color: SakuColors.ink,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Calm flat hairline Safe-to-Spend summary card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: SakuColors.surface,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: SakuColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          safeToSpendSummary.isIncomplete
                              ? 'Sisa Aman Sementara'
                              : 'Sisa Aman',
                          style: const TextStyle(
                            color: SakuColors.inkMuted,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${safeToSpendSummary.daysUntilAllowance} hari lagi',
                            textAlign: TextAlign.right,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: SakuColors.inkMuted,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        safeToSpendSummary.amountLabel,
                        style: TextStyle(
                          color: safeToSpendSummary.isTight
                              ? SakuColors.danger
                              : SakuColors.ink,
                          fontSize: 27,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.8,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    IncompleteBalanceNote(
                      margin: const EdgeInsets.only(top: 10),
                      isCompact: true,
                      unfilled: safeToSpendSummary.unfilledWallets,
                      onTap: onFillBalancesTap,
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _PlanningQuickAction(
                            label: 'Coba Dulu',
                            icon: Icons.science_outlined,
                            assetPath: RupopiAssets.featCobaDulu,
                            isPrimary: true,
                            onTap: onTryFirstTap,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _PlanningQuickAction(
                            label: 'Susun Ulang',
                            icon: Icons.tune_rounded,
                            assetPath: RupopiAssets.featSusunUlang,
                            isPrimary: false,
                            onTap: onReplanTap,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Clean Segmented Tabs with inline per-tab warning count badges
              SegmentedPill<PlanningTab>(
                selected: activeTab,
                onChanged: onTabChanged,
                badges: tabAlertCounts,
                items: const [
                  (value: PlanningTab.savings, label: 'Tabungan'),
                  (value: PlanningTab.budgets, label: 'Budget'),
                  (value: PlanningTab.bills, label: 'Tagihan'),
                  (value: PlanningTab.entrusted, label: 'Titipan'),
                ],
              ),
              const SizedBox(height: 18),

              // Direct canvas content (eliminates box-inside-box clutter)
              switch (activeTab) {
                PlanningTab.savings => const SavingsGoalsSection(),
                PlanningTab.budgets => const BudgetPlannerSection(),
                PlanningTab.bills => const BillsDebtsSection(),
                PlanningTab.entrusted => const EntrustedFundsSection(),
              },

              if (plannedPurchases.isNotEmpty) ...[
                const SizedBox(height: 18),
                const Text(
                  'Ditinjau Saat Kiriman Masuk',
                  style: TextStyle(
                    color: SakuColors.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  decoration: BoxDecoration(
                    color: SakuColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: SakuColors.border),
                  ),
                  child: Column(
                    children: [
                      for (var i = 0; i < plannedPurchases.length; i++) ...[
                        _PlannedPurchaseRow(
                          item: plannedPurchases[i],
                          onScan: () =>
                              onScanPlannedPurchase(plannedPurchases[i]),
                          onDelete: () =>
                              onDeletePlannedPurchase(plannedPurchases[i].id),
                        ),
                        if (i < plannedPurchases.length - 1)
                          const Divider(
                            height: 1,
                            indent: 16,
                            endIndent: 16,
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
            );
          },
        ),
      ),
    );
  }
}

class _PlanningQuickAction extends StatelessWidget {
  const _PlanningQuickAction({
    required this.label,
    required this.icon,
    this.assetPath,
    required this.isPrimary,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final String? assetPath;
  final bool isPrimary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return BouncyTap(
      onTap: onTap,
      scaleDown: 0.96,
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: isPrimary ? SakuColors.lime : SakuColors.surface,
          borderRadius: BorderRadius.circular(999),
          border: isPrimary ? null : Border.all(color: SakuColors.border),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (assetPath != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(7),
                child: Image.asset(
                  assetPath!,
                  width: 22,
                  height: 22,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.medium,
                ),
              )
            else
              Icon(
                icon,
                size: 15,
                color: isPrimary ? SakuColors.onRupi : SakuColors.ink,
              ),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: isPrimary ? SakuColors.onRupi : SakuColors.ink,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlannedPurchaseRow extends StatelessWidget {
  const _PlannedPurchaseRow({
    required this.item,
    required this.onScan,
    required this.onDelete,
  });

  final PlannedPurchaseModel item;
  final VoidCallback onScan;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final cat = CategoryCatalog.byId(item.categoryId);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          CategoryAvatar(
            icon: cat.icon,
            color: cat.color,
            assetPath: cat.assetPath,
            size: 36,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: SakuColors.ink,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  '${SakuFormatters.rupiah(item.price)} - ${SakuFormatters.shortDate(item.reviewDate)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: SakuColors.inkMuted,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          BouncyTap(
            onTap: onScan,
            scaleDown: 0.95,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              decoration: BoxDecoration(
                color: SakuColors.lime,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                AppPlatform.isWeb ? 'Catat' : 'Scan',
                style: const TextStyle(
                  color: SakuColors.onRupi,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          IconButton(
            onPressed: onDelete,
            tooltip: 'Hapus rencana belanja',
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
            icon: const Icon(
              Icons.close_rounded,
              size: 16,
              color: SakuColors.inkMuted,
            ),
          ),
        ],
      ),
    );
  }
}
