import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/insight_date_filter.dart';
import 'package:sakuflow/src/lib/insight_summary.dart';

import '../../data/category_catalog.dart';
import '../../data/transaction_model.dart';
import '../atoms/index.dart';
import '../molecules/index.dart';
import '../providers/finance_provider.dart';
import 'transaction_detail_page.dart';

/// Rincian satu kategori dari halaman Insight: totalnya, sisa budgetnya, dan
/// semua transaksinya di periode itu.
class CategoryInsightPage extends StatelessWidget {
  const CategoryInsightPage({
    super.key,
    required this.categoryId,
    required this.filter,
    required this.isExpense,
  });

  final String categoryId;
  final InsightDateFilter filter;
  final bool isExpense;

  static Future<void> open(
    BuildContext context, {
    required String categoryId,
    required InsightDateFilter filter,
    required bool isExpense,
  }) => SakuPage.open<void>(
    context,
    (_) => CategoryInsightPage(
      categoryId: categoryId,
      filter: filter,
      isExpense: isExpense,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    final category = CategoryCatalog.byId(categoryId);
    final summary = InsightSummary.from(
      transactions: provider.transactions,
      filter: filter,
    );
    final item =
        (isExpense ? summary.expenseCategories : summary.incomeCategories)
            .where((c) => c.id == categoryId)
            .firstOrNull;
    final items = provider.transactions
        .where(
          (t) =>
              t.categoryId == categoryId &&
              filter.matches(t.occurredAt) &&
              (isExpense
                  ? t.isNetOutflow
                  : t.type == TransactionType.income && !t.isEntrusted),
        )
        .toList();
    final budget = isExpense && filter.preset == InsightPeriodPreset.thisMonth
        ? provider.currentMonthBudgets
              .where((b) => b.categoryId == categoryId)
              .firstOrNull
        : null;
    final amount = item?.amount ?? 0;
    final before = item?.previousAmount;
    final difference = before == null ? 0.0 : amount - before;

    return SakuPage(
      title: category.label,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageIntro(
            leading: CategoryAvatar(
              icon: category.icon,
              color: category.color,
              assetPath: category.assetPath,
              size: 60,
            ),
            title: SakuFormatters.rupiah(amount),
            subtitle: '${filter.title}, ${items.length} transaksi',
          ),
          const SizedBox(height: 24),
          FormGroup(
            indent: 16,
            children: [
              DetailRow(
                label: isExpense ? 'Bagian pengeluaran' : 'Bagian pemasukan',
                value: '${((item?.share ?? 0) * 100).round()}%',
              ),
              DetailRow(
                label: 'Rata-rata per transaksi',
                value: SakuFormatters.rupiah(
                  items.isEmpty ? 0 : amount / items.length,
                ),
              ),
              if (before != null)
                DetailRow(
                  label: 'Dibanding ${summary.previousName}',
                  value: difference.abs() < 1000
                      ? 'Hampir sama'
                      : '${difference > 0 ? 'Naik' : 'Turun'} '
                            '${SakuFormatters.rupiah(difference.abs())}',
                  valueColor: difference.abs() < 1000
                      ? SakuColors.ink
                      : (difference > 0) == isExpense
                      ? SakuColors.warning
                      : SakuColors.positive,
                ),
              if (budget != null)
                DetailRow(
                  label: 'Sisa budget',
                  value: budget.limitAmount >= amount
                      ? '${SakuFormatters.rupiah(budget.limitAmount - amount)} '
                            'dari ${SakuFormatters.compactRupiah(budget.limitAmount)}'
                      : 'Lewat ${SakuFormatters.rupiah(amount - budget.limitAmount)}',
                  valueColor: budget.limitAmount >= amount
                      ? SakuColors.ink
                      : SakuColors.danger,
                ),
            ],
          ),
          const SizedBox(height: 28),
          const FieldLabel('Transaksi'),
          for (final (i, tx) in items.indexed) ...[
            if (i > 0)
              const Divider(height: 1, indent: 58, color: SakuColors.border),
            TransactionRow(
              transaction: tx,
              wallet: provider.walletsById[tx.walletId],
              showPlainType: false,
              onTap: () => TransactionDetailPage.open(
                context,
                transaction: tx,
                walletsById: provider.walletsById,
                onDelete: provider.deleteTransaction,
              ),
            ),
          ],
          if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'Tidak ada transaksi di periode ini.',
                textAlign: TextAlign.center,
                style: TextStyle(color: SakuColors.inkMuted, fontSize: 13.5),
              ),
            ),
        ],
      ),
    );
  }
}
