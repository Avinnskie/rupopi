import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/insight_date_filter.dart';
import 'package:sakuflow/src/lib/insight_summary.dart';
import 'package:sakuflow/src/lib/voucher_insight.dart';

import '../molecules/index.dart';
import '../providers/finance_provider.dart';
import 'transaction_detail_page.dart';

/// Rincian voucher satu periode: beneran hemat atau tidak, seberapa besar
/// potongannya, dan apakah voucher bikin belanjanya membesar.
class VoucherInsightPage extends StatelessWidget {
  const VoucherInsightPage({super.key, required this.filter});

  final InsightDateFilter filter;

  static Future<void> open(
    BuildContext context, {
    required InsightDateFilter filter,
  }) => SakuPage.open<void>(context, (_) => VoucherInsightPage(filter: filter));

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    final insight = VoucherInsight.from(
      transactions: provider.transactions,
      summary: InsightSummary.from(
        transactions: provider.transactions,
        filter: filter,
      ),
    );
    if (insight.isEmpty) {
      // Terjadi kalau transaksi terakhirnya dihapus dari halaman ini.
      return SakuPage(
        title: 'Hemat Voucher',
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 48),
          child: Text(
            'Tidak ada voucher di periode ini.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: SakuColors.inkMuted, fontSize: 13.5),
          ),
        ),
      );
    }

    final months = VoucherInsight.monthly(
      provider.transactions,
      filter.chartAnchorMonth,
    );
    return SakuPage(
      title: 'Hemat Voucher',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            filter.title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: SakuColors.inkMuted,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 14),
          VoucherTicket(insight: insight),
          const SizedBox(height: 32),
          _PriceSplit(insight: insight),
          const SizedBox(height: 32),
          _HabitComparison(habit: insight.habit),
          if (months.length > 1) ...[
            const SizedBox(height: 32),
            _MonthlySavings(months: months, selected: filter),
          ],
          const SizedBox(height: 32),
          const _Title('Belanja pakai voucher'),
          for (final (i, tx) in insight.items.indexed) ...[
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
        ],
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        text,
        style: const TextStyle(
          color: SakuColors.ink,
          fontSize: 18,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.35,
        ),
      ),
    );
  }
}

const _noteStyle = TextStyle(
  color: SakuColors.inkMuted,
  fontSize: 13.5,
  height: 1.45,
  fontWeight: FontWeight.w500,
  fontFeatures: [FontFeature.tabularFigures()],
);

/// Harga asli dibelah dua: yang tetap dibayar dan yang dipotong.
class _PriceSplit extends StatelessWidget {
  const _PriceSplit({required this.insight});

  final VoucherInsight insight;

  @override
  Widget build(BuildContext context) {
    final percent = (insight.savedShare * 100).round().clamp(1, 99);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Title('Harga aslinya dipotong $percent%'),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: Row(
            children: [
              Expanded(
                flex: 100 - percent,
                child: Container(height: 18, color: SakuColors.ink),
              ),
              const SizedBox(width: 2),
              Expanded(
                flex: percent,
                child: Container(height: 18, color: SakuColors.positiveBright),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _SplitFigure(
                color: SakuColors.ink,
                label: 'Kamu bayar',
                amount: insight.paid,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _SplitFigure(
                color: SakuColors.positiveBright,
                label: 'Dipotong voucher',
                amount: insight.saved,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SplitFigure extends StatelessWidget {
  const _SplitFigure({
    required this.color,
    required this.label,
    required this.amount,
  });

  final Color color;
  final String label;
  final double amount;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: _noteStyle.copyWith(fontSize: 12.5)),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  SakuFormatters.rupiah(amount),
                  style: const TextStyle(
                    color: SakuColors.ink,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Sekali belanja dengan voucher dibanding belanja biasa di kategori yang sama.
class _HabitComparison extends StatelessWidget {
  const _HabitComparison({required this.habit});

  final VoucherHabit? habit;

  @override
  Widget build(BuildContext context) {
    final habit = this.habit;
    if (habit == null) {
      return const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Title('Apakah belanjanya membesar?'),
          Text(
            'Rupi butuh minimal ${VoucherInsight.minimumUsual} belanja tanpa '
            'voucher di kategori yang sama supaya bisa membandingkan.',
            style: _noteStyle,
          ),
        ],
      );
    }
    final highest = math.max(habit.averagePaid, habit.usualPaid);
    final gap = SakuFormatters.rupiah(habit.difference.abs());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Title(
          habit.isBigger
              ? 'Hati-hati, belanjanya membesar'
              : habit.isSame
              ? 'Besar belanjanya sama saja'
              : 'Belanjanya tidak ikut membesar',
        ),
        _HabitBar(
          label: 'Pakai voucher',
          amount: habit.averagePaid,
          share: habit.averagePaid / highest,
          color: habit.isBigger
              ? SakuColors.warning
              : SakuColors.positiveBright,
        ),
        const SizedBox(height: 14),
        _HabitBar(
          label: 'Biasanya, tanpa voucher',
          amount: habit.usualPaid,
          share: habit.usualPaid / highest,
          color: const AdaptiveColor(0xFFC9C2CD, 0xFF655B70),
        ),
        const SizedBox(height: 14),
        Text(
          habit.isSame
              ? 'Sekali belanja, yang kamu bayar hampir sama dengan atau tanpa '
                    'voucher.'
              : 'Sekali belanja pakai voucher, kamu bayar $gap lebih '
                    '${habit.isBigger ? 'banyak' : 'sedikit'} dari biasanya di '
                    'kategori yang sama.',
          style: _noteStyle,
        ),
      ],
    );
  }
}

class _HabitBar extends StatelessWidget {
  const _HabitBar({
    required this.label,
    required this.amount,
    required this.share,
    required this.color,
  });

  final String label;
  final double amount;
  final double share;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: SakuColors.inkSecondary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              SakuFormatters.rupiah(amount),
              style: const TextStyle(
                color: SakuColors.ink,
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: share.clamp(0.02, 1.0),
          child: Container(
            height: 12,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        ),
      ],
    );
  }
}

class _MonthlySavings extends StatelessWidget {
  const _MonthlySavings({required this.months, required this.selected});

  static const _plotHeight = 84.0;

  final List<VoucherMonth> months;
  final InsightDateFilter selected;

  @override
  Widget build(BuildContext context) {
    final highest = months.fold(1.0, (top, m) => math.max(top, m.saved));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Title('Hemat voucher per bulan'),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final item in months) Expanded(child: _column(item, highest)),
          ],
        ),
      ],
    );
  }

  Widget _column(VoucherMonth item, double highest) {
    final isSelected = !selected.isMonth || selected.isSameMonth(item.month);
    return Semantics(
      label:
          '${SakuFormatters.monthLongLabel(item.month)}, hemat '
          '${SakuFormatters.rupiah(item.saved)}',
      excludeSemantics: true,
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              item.saved > 0
                  ? SakuFormatters.compactRupiah(
                      item.saved,
                    ).replaceFirst('Rp ', '')
                  : '-',
              style: TextStyle(
                color: isSelected ? SakuColors.ink : SakuColors.inkMuted,
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 5),
          Container(
            width: 22,
            height: item.saved <= 0
                ? 2
                : math.max(5, _plotHeight * item.saved / highest),
            decoration: BoxDecoration(
              color: item.saved <= 0
                  ? SakuColors.border
                  : SakuColors.positiveBright.withValues(
                      alpha: isSelected ? 1 : 0.34,
                    ),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(5),
              ),
            ),
          ),
          const SizedBox(height: 7),
          Text(
            SakuFormatters.monthShortName(item.month.month),
            style: TextStyle(
              color: isSelected ? SakuColors.ink : SakuColors.inkMuted,
              fontSize: 12.5,
              fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
