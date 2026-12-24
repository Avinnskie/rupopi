import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/budget_model.dart';
import '../../data/category_catalog.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/rupopi_assets.dart';
import '../atoms/index.dart';
import '../molecules/index.dart';
import '../providers/finance_provider.dart';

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
              onPressed: () => _openBudgetForm(context),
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
                    onPressed: () => _openBudgetForm(context),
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
              onEdit: () => _openBudgetForm(context, existing: b),
              onDelete: () => provider.deleteBudget(b.id),
            ),
          ),
      ],
    );
  }

  void _openBudgetForm(BuildContext context, {BudgetModel? existing}) {
    var selectedCategoryId = existing?.categoryId ?? 'food';
    final limitCtrl = TextEditingController(
      text: existing != null
          ? SakuFormatters.formatPlainNumber(existing.limitAmount)
          : '',
    );
    var threshold = existing?.warningThreshold ?? 0.80;
    String? limitError;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SakuColors.lightSheet,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  14,
                  20,
                  20 + MediaQuery.of(ctx).viewInsets.bottom,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                    const SheetHandle(),
                    Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.asset(
                            RupopiAssets.featBudget,
                            width: 38,
                            height: 38,
                            fit: BoxFit.cover,
                            filterQuality: FilterQuality.medium,
                          ),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Text(
                            existing == null
                                ? 'Atur Limit Budget Kategori'
                                : 'Ubah Limit Budget',
                            style: const TextStyle(
                              color: SakuColors.textOnLightPrimary,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: CategoryCatalog.expenseCategories
                          .where((c) => c.id != 'savings_out')
                          .map((cat) {
                        final isSel = cat.id == selectedCategoryId;
                        return GestureDetector(
                          onTap: () =>
                              setModalState(() => selectedCategoryId = cat.id),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: isSel
                                  ? SakuColors.textOnLightPrimary
                                  : SakuColors.lightSoftSurface,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              cat.label,
                              style: TextStyle(
                                color: isSel
                                    ? Colors.white
                                    : SakuColors.textOnLightPrimary,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    AppTextField(
                      controller: limitCtrl,
                      label: 'Limit Pengeluaran Bulanan (Rp)',
                      hint: '1.500.000',
                      prefixIcon: Icons.shield_outlined,
                      isCurrency: true,
                      errorText: limitError,
                      onChanged: (_) {
                        if (limitError != null) {
                          setModalState(() => limitError = null);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Text(
                            'Peringatan dini saat terpakai',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: SakuColors.textOnLightMuted,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${(threshold * 100).round()}%',
                          style: const TextStyle(
                            color: SakuColors.textOnLightPrimary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: threshold,
                      min: 0.50,
                      max: 0.95,
                      divisions: 9,
                      activeColor: SakuColors.textOnLightPrimary,
                      onChanged: (v) => setModalState(() => threshold = v),
                    ),
                    const SizedBox(height: 10),
                    PillButton(
                      label: 'Simpan Budget',
                      variant: PillButtonVariant.darkSolid,
                      expand: true,
                      onPressed: () async {
                        final limit =
                            SakuFormatters.parseRupiahInput(limitCtrl.text);
                        if (limit <= 0) {
                          setModalState(
                            () => limitError = 'Limit pengeluaran perlu diisi',
                          );
                          SakuToast.warning(
                            ctx,
                            title: 'Limit budget perlu diisi',
                            subtitle:
                                'Masukkan nominal batas pengeluaran lebih dari Rp 0.',
                          );
                          return;
                        }
                        await context.read<FinanceProvider>().upsertBudget(
                              categoryId: selectedCategoryId,
                              limitAmount: limit,
                              warningThreshold: threshold,
                            );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        if (context.mounted) {
                          final catName =
                              CategoryCatalog.byId(selectedCategoryId).label;
                          SakuToast.show(
                            context,
                            title: 'Budget $catName Tersimpan',
                            subtitle: 'Limit ${SakuFormatters.rupiah(limit)}',
                          );
                        }
                      },
                    ),
                  ],
                ),
              ),
              ),
            );
          },
        );
      },
    );
  }
}
