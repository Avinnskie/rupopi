import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/budget_model.dart';

import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/rupopi_assets.dart';
import '../atoms/index.dart';
import '../molecules/index.dart';
import '../providers/finance_provider.dart';
import 'budget_form_page.dart';

class BudgetPlannerSection extends StatelessWidget {
  const BudgetPlannerSection({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    final budgets = provider.currentMonthBudgets;
    final spendMap = provider.currentMonthSpendByCategory;

    final warningCount = budgets.where((b) {
      final h = b.evaluateHealth(spendMap[b.categoryId] ?? 0);
      return h == BudgetHealth.warning || h == BudgetHealth.exceeded;
    }).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Budget Bulanan',
                    style: TextStyle(
                      color: SakuColors.textOnLightPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    SakuFormatters.monthLabel(DateTime.now()),
                    style: const TextStyle(
                      color: SakuColors.textOnLightMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            PillButton(
              label: 'Atur Limit',
              icon: Icons.tune_rounded,
              variant: PillButtonVariant.darkSolid,
              compact: true,
              onPressed: () => BudgetFormPage.open(context),
            ),
          ],
        ),
        if (warningCount > 0) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
            decoration: BoxDecoration(
              color: SakuColors.warning.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: SakuColors.warning.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  color: SakuColors.warning,
                  size: 17,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '$warningCount kategori mendekati atau melewati batas budget.',
                    style: const TextStyle(
                      color: SakuColors.ink,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (budgets.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 12),
            child: Center(
              child: Column(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.asset(
                      RupopiAssets.featBudget,
                      width: 54,
                      height: 54,
                      fit: BoxFit.cover,
                      filterQuality: FilterQuality.medium,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Belum ada batas budget bulanan',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: SakuColors.ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Atur limit pengeluaran per kategori agar langsung dapat peringatan dini.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: SakuColors.inkMuted,
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 14),
                  PillButton(
                    label: 'Atur Limit Pertama',
                    icon: Icons.add_rounded,
                    variant: PillButtonVariant.darkSolid,
                    compact: true,
                    onPressed: () => BudgetFormPage.open(context),
                  ),
                ],
              ),
            ),
          )
        else
          ...budgets.map(
            (b) => BudgetProgressCard(
              budget: b,
              spent: spendMap[b.categoryId] ?? 0,
              onEdit: () => BudgetFormPage.open(context, existing: b),
              onDelete: () => provider.deleteBudget(b.id),
            ),
          ),
      ],
    );
  }
}
