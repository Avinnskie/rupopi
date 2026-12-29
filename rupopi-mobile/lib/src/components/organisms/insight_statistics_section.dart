import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/insight_date_filter.dart';
import 'package:sakuflow/src/lib/insight_summary.dart';
import 'package:sakuflow/src/lib/report_exporter.dart';
import 'package:sakuflow/src/lib/ride_summary.dart';
import 'package:sakuflow/src/lib/voucher_insight.dart';

import '../../data/category_catalog.dart';
import '../atoms/index.dart';
import '../molecules/index.dart';
import '../providers/finance_provider.dart';
import 'category_insight_page.dart';
import 'transaction_calculator_page.dart';
import 'voucher_insight_page.dart';

/// Isi tab Statistik di halaman Insight. Urutannya mengikuti pertanyaan
/// pengguna: sudah berapa, lebih boros atau tidak, habis ke mana, dan
/// bagaimana dibanding bulan-bulan sebelumnya.
class InsightStatisticsSection extends StatefulWidget {
  const InsightStatisticsSection({
    super.key,
    required this.filter,
    required this.onFilterChanged,
  });

  final InsightDateFilter filter;
  final ValueChanged<InsightDateFilter> onFilterChanged;

  @override
  State<InsightStatisticsSection> createState() =>
      _InsightStatisticsSectionState();
}

class _InsightStatisticsSectionState extends State<InsightStatisticsSection> {
  static const _collapsedCategories = 5;

  InsightMetric _metric = InsightMetric.expense;
  bool _showAllCategories = false;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    final summary = InsightSummary.from(
      transactions: provider.transactions,
      filter: widget.filter,
    );
    final isEmpty = summary.transactionCount == 0;
    final ride = RideSummary.from(
      transactions: provider.transactions,
      filter: widget.filter,
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        4,
        20,
        32 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isEmpty)
            _EmptyPeriod(filter: widget.filter)
          else ...[
            _MetricTabs(
              summary: summary,
              selected: _metric,
              onChanged: (next) => setState(() {
                _metric = next;
                _showAllCategories = false;
              }),
            ),
            const SizedBox(height: 22),
            _Headline(summary: summary, metric: _metric),
            const SizedBox(height: 20),
            InsightProgressChart(summary: summary, metric: _metric),
            const SizedBox(height: 10),
            _ChartLegend(summary: summary, metric: _metric),
            const SizedBox(height: 24),
            if (_metric != InsightMetric.income && summary.expense > 0) ...[
              _VoucherHighlight(summary: summary, provider: provider),
              const SizedBox(height: 12),
            ],
            _KeyFigures(summary: summary, metric: _metric),
            if (!ride.isEmpty) ...[
              const SizedBox(height: 12),
              _RideResult(ride: ride),
            ],
            if (summary.spentShare != null) ...[
              const SizedBox(height: 12),
              _SpentOfIncome(summary: summary),
            ],
            ..._categories(context, summary, provider),
          ],
          _RecentMonths(
            filter: widget.filter,
            provider: provider,
            onFilterChanged: widget.onFilterChanged,
          ),
          if (summary.savedToGoals > 0) ...[
            const SizedBox(height: 34),
            const _SectionTitle('Yang berhasil kamu sisihkan'),
            FormGroup(
              indent: 16,
              children: [
                DetailRow(
                  label: 'Disetor ke tabungan',
                  value: SakuFormatters.rupiah(summary.savedToGoals),
                ),
              ],
            ),
          ],
          const SizedBox(height: 34),
          _ReportDownloads(provider: provider),
        ],
      ),
    );
  }

  List<Widget> _categories(
    BuildContext context,
    InsightSummary summary,
    FinanceProvider provider,
  ) {
    if (_metric == InsightMetric.remaining) return const [];
    final isExpense = _metric == InsightMetric.expense;
    final all = isExpense
        ? summary.expenseCategories
        : summary.incomeCategories;
    if (all.isEmpty) return const [];
    final visible = _showAllCategories
        ? all
        : all.take(_collapsedCategories).toList(growable: false);

    return [
      const SizedBox(height: 34),
      _SectionTitle(
        isExpense ? 'Ke mana uangnya pergi' : 'Dari mana uangnya datang',
      ),
      for (final item in visible)
        _CategoryRow(
          item: item,
          isExpense: isExpense,
          previousName: summary.previousName,
          onTap: () => CategoryInsightPage.open(
            context,
            categoryId: item.id,
            filter: widget.filter,
            isExpense: isExpense,
          ),
        ),
      if (all.length > _collapsedCategories)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: const Size(44, 44),
            ),
            onPressed: () =>
                setState(() => _showAllCategories = !_showAllCategories),
            child: Text(
              _showAllCategories
                  ? 'Tampilkan lebih sedikit'
                  : 'Lihat ${all.length - _collapsedCategories} kategori lain',
              style: const TextStyle(fontSize: 13.5),
            ),
          ),
        ),
    ];
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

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

/// Tiga angka utama periode ini. Yang dipilih menentukan isi grafik.
class _MetricTabs extends StatelessWidget {
  const _MetricTabs({
    required this.summary,
    required this.selected,
    required this.onChanged,
  });

  final InsightSummary summary;
  final InsightMetric selected;
  final ValueChanged<InsightMetric> onChanged;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 310;
        return Row(
          children: [
            for (final metric in InsightMetric.values) ...[
              if (metric.index > 0) const SizedBox(width: 8),
              Expanded(child: _tab(metric, isNarrow)),
            ],
          ],
        );
      },
    );
  }

  Widget _tab(InsightMetric metric, bool isNarrow) {
    final isSelected = metric == selected;
    final amount = summary.total(metric);
    return Semantics(
      button: true,
      selected: isSelected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onChanged(metric);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.fromLTRB(12, 11, 10, 12),
          decoration: BoxDecoration(
            color: isSelected ? SakuColors.rupiSoft : SakuColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isSelected ? SakuColors.ink : SakuColors.border,
              width: isSelected ? 1.6 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _FittedLine(
                height: 17,
                child: Text(
                  metric.label,
                  style: TextStyle(
                    color: isSelected
                        ? SakuColors.inkSecondary
                        : SakuColors.inkMuted,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              _FittedLine(
                height: 20,
                child: Text(
                  isNarrow
                      ? SakuFormatters.compactRupiah(amount)
                      : SakuFormatters.rupiah(amount),
                  style: TextStyle(
                    color: metric == InsightMetric.remaining && amount < 0
                        ? SakuColors.danger
                        : SakuColors.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                    fontFeatures: const [FontFeature.tabularFigures()],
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

/// Satu baris yang mengecil kalau tidak muat, dengan tinggi yang tetap supaya
/// ketiga angka tetap sejajar.
class _FittedLine extends StatelessWidget {
  const _FittedLine({required this.height, required this.child});

  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.textScalerOf(context).scale(height),
      width: double.infinity,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: child,
      ),
    );
  }
}

/// Satu kalimat yang membandingkan periode ini dengan periode lalu. Raut Rupi
/// ikut berubah sesuai kabarnya.
class _Headline extends StatelessWidget {
  const _Headline({required this.summary, required this.metric});

  final InsightSummary summary;
  final InsightMetric metric;

  @override
  Widget build(BuildContext context) {
    final verdict = InsightVerdict.of(summary, metric);
    return Row(
      children: [
        if (verdict.direction != 0) ...[
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: verdict.color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              verdict.direction > 0
                  ? Icons.arrow_upward_rounded
                  : Icons.arrow_downward_rounded,
              size: 19,
              color: verdict.color,
            ),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Text(
            verdict.text,
            style: const TextStyle(
              color: SakuColors.ink,
              fontSize: 16.5,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
              height: 1.35,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(width: 14),
        RupiInteractiveMascot(width: 74, height: 66, mood: verdict.mood),
      ],
    );
  }
}

/// Kesimpulan satu kalimat dari perbandingan dua periode.
class InsightVerdict {
  const InsightVerdict._(this.text, this.direction, this.color, this.mood);

  factory InsightVerdict.of(InsightSummary summary, InsightMetric metric) {
    final before = summary.previousAtSamePoint(metric);
    if (before == null) {
      final name = summary.previousName;
      return InsightVerdict._(
        name.isEmpty
            ? 'Dari semua catatanmu'
            : 'Belum ada catatan $name untuk dibandingkan',
        0,
        SakuColors.inkMuted,
        RupiMood.happy,
      );
    }
    final difference = summary.total(metric) - before;
    final reference =
        '${summary.previousName}${summary.isRunning ? ' di hari yang sama' : ''}';
    final threshold = math.max(before.abs() * 0.01, 1000);
    if (difference.abs() < threshold) {
      return InsightVerdict._(
        'Hampir sama dengan $reference',
        0,
        SakuColors.inkSecondary,
        RupiMood.happy,
      );
    }
    final isUp = difference > 0;
    final isGood = metric == InsightMetric.expense ? !isUp : isUp;
    final word = switch (metric) {
      InsightMetric.expense => isUp ? 'lebih banyak' : 'lebih hemat',
      _ => isUp ? 'lebih banyak' : 'lebih sedikit',
    };
    return InsightVerdict._(
      '${SakuFormatters.rupiah(difference.abs())} $word dari $reference',
      isUp ? 1 : -1,
      isGood ? SakuColors.positive : SakuColors.warning,
      isGood ? RupiMood.proud : RupiMood.cautious,
    );
  }

  final String text;

  /// 1 naik, -1 turun, 0 tanpa arah.
  final int direction;
  final Color color;
  final RupiMood mood;
}

class _ChartLegend extends StatelessWidget {
  const _ChartLegend({required this.summary, required this.metric});

  final InsightSummary summary;
  final InsightMetric metric;

  @override
  Widget build(BuildContext context) {
    if (summary.previousSeries(metric) == null) return const SizedBox.shrink();
    return Wrap(
      spacing: 18,
      runSpacing: 6,
      children: [
        _LegendItem(
          color: metric.color,
          label: summary.filter.isMonth
              ? SakuFormatters.monthLongName(summary.start.month)
              : summary.filter.title,
          isLine: true,
        ),
        _LegendItem(
          color: InsightProgressChart.previousColor,
          label: summary.previousName,
          isLine: true,
        ),
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.color,
    required this.label,
    this.isLine = false,
  });

  final Color color;
  final String label;
  final bool isLine;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: isLine ? 16 : 9,
          height: isLine ? 3 : 9,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 7),
        Text(
          label,
          style: const TextStyle(
            color: SakuColors.inkSecondary,
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

/// Sorotan voucher. Tanpa voucher, tempatnya diisi ajakan singkat selama
/// periodenya masih berjalan.
class _VoucherHighlight extends StatelessWidget {
  const _VoucherHighlight({required this.summary, required this.provider});

  final InsightSummary summary;
  final FinanceProvider provider;

  @override
  Widget build(BuildContext context) {
    final insight = VoucherInsight.from(
      transactions: provider.transactions,
      summary: summary,
    );
    if (!insight.isEmpty) {
      return VoucherTicket(
        insight: insight,
        onTap: () => VoucherInsightPage.open(context, filter: summary.filter),
      );
    }
    if (!summary.filter.matches(DateTime.now())) return const SizedBox.shrink();
    return FormGroup(
      children: [
        FormValueRow(
          icon: Icons.local_offer_outlined,
          label: 'Belum ada voucher tercatat',
          value: 'Isi potongannya saat mencatat',
          onTap: () => TransactionCalculatorPage.open(context),
        ),
      ],
    );
  }
}

/// Khusus driver ojol: hasil narik dikurangi modalnya.
class _RideResult extends StatelessWidget {
  const _RideResult({required this.ride});

  final RideSummary ride;

  @override
  Widget build(BuildContext context) {
    return FormGroup(
      indent: 16,
      children: [
        DetailRow(
          label: 'Hasil narik ojol',
          value: SakuFormatters.rupiah(ride.income),
        ),
        DetailRow(
          label: 'Modal ojol',
          value: '-${SakuFormatters.rupiah(ride.cost)}',
        ),
        DetailRow(
          label: 'Bersih',
          value: SakuFormatters.rupiah(ride.net),
          valueColor: ride.net < 0 ? SakuColors.danger : SakuColors.positive,
        ),
        if (ride.workDays > 1)
          DetailRow(
            label: 'Rata-rata per hari narik',
            value:
                '${SakuFormatters.rupiah(ride.netPerDay)}, '
                '${ride.workDays} hari',
          ),
      ],
    );
  }
}

/// Dua angka pendukung di bawah grafik.
class _KeyFigures extends StatelessWidget {
  const _KeyFigures({required this.summary, required this.metric});

  final InsightSummary summary;
  final InsightMetric metric;

  @override
  Widget build(BuildContext context) {
    final (first, second) = switch (metric) {
      InsightMetric.expense => (
        (
          'Rata-rata per hari',
          SakuFormatters.rupiah(summary.dailyAverage),
          'selama ${summary.elapsedDays} hari',
        ),
        (
          'Hari terboros',
          SakuFormatters.rupiah(summary.busiestAmount),
          summary.busiestDay == null
              ? '-'
              : SakuFormatters.dayMonth(summary.busiestDay!),
        ),
      ),
      InsightMetric.income => (
        (
          'Sumber terbesar',
          SakuFormatters.rupiah(
            summary.incomeCategories.firstOrNull?.amount ?? 0,
          ),
          summary.incomeCategories.isEmpty
              ? '-'
              : CategoryCatalog.byId(summary.incomeCategories.first.id).label,
        ),
        (
          'Uang masuk tercatat',
          '${summary.incomeCategories.fold(0, (n, c) => n + c.count)} kali',
          'di ${summary.filter.title}',
        ),
      ),
      InsightMetric.remaining => (
        ('Uang masuk', SakuFormatters.rupiah(summary.income), null),
        ('Uang keluar', SakuFormatters.rupiah(summary.expense), null),
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: BoxDecoration(
        color: SakuColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: SakuColors.border),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Expanded(child: _figure(first)),
            const VerticalDivider(width: 1, color: SakuColors.border),
            Expanded(child: _figure(second)),
          ],
        ),
      ),
    );
  }

  Widget _figure((String, String, String?) data) {
    final (label, value, note) = data;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: _smallStyle),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                color: SakuColors.ink,
                fontSize: 17,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
          if (note != null) ...[
            const SizedBox(height: 3),
            Text(note, style: _smallStyle),
          ],
        ],
      ),
    );
  }

  static const _smallStyle = TextStyle(
    color: SakuColors.inkMuted,
    fontSize: 12,
    height: 1.3,
    fontWeight: FontWeight.w500,
  );
}

/// Seberapa banyak uang masuk yang sudah terpakai, dibanding seberapa jauh
/// periodenya sudah berjalan.
class _SpentOfIncome extends StatelessWidget {
  const _SpentOfIncome({required this.summary});

  final InsightSummary summary;

  @override
  Widget build(BuildContext context) {
    final share = summary.spentShare!;
    final percent = (share * 100).round();
    final elapsed = summary.elapsedDays / summary.totalDays;
    final isOver = share > 1;
    final isAhead = summary.isRunning && share > elapsed + 0.05;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 15),
      decoration: BoxDecoration(
        color: SakuColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: SakuColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isOver
                ? 'Keluar lebih besar dari uang masuk'
                : '$percent% uang masuk sudah terpakai',
            style: const TextStyle(
              color: SakuColors.ink,
              fontSize: 15,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.25,
            ),
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) => SizedBox(
              height: 22,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 5,
                    child: _Track(
                      value: share.clamp(0.0, 1.0),
                      color: isOver ? SakuColors.danger : SakuColors.rupi,
                      height: 12,
                    ),
                  ),
                  if (summary.isRunning)
                    Positioned(
                      left: (constraints.maxWidth * elapsed).clamp(
                        1,
                        constraints.maxWidth - 3,
                      ),
                      child: Container(
                        width: 2.5,
                        height: 22,
                        decoration: BoxDecoration(
                          color: SakuColors.ink,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 11),
          Text(
            [
              '${SakuFormatters.rupiah(summary.expense)} dari '
                  '${SakuFormatters.rupiah(summary.income)}.',
              if (summary.isRunning)
                isOver || isAhead
                    ? 'Garis tegak menandai hari ini, jadi pakainya sedikit lebih cepat dari waktunya.'
                    : 'Garis tegak menandai hari ini, jadi lajunya masih aman.',
            ].join(' '),
            style: const TextStyle(
              color: SakuColors.inkMuted,
              fontSize: 12.5,
              height: 1.45,
              fontWeight: FontWeight.w500,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _Track extends StatelessWidget {
  const _Track({required this.value, required this.color, this.height = 7});

  final double value;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: Container(
        height: height,
        color: const AdaptiveColor(0xFFF1EDEA, 0xFF332C3A),
        alignment: Alignment.centerLeft,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: value),
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOutCubic,
          builder: (_, factor, _) => FractionallySizedBox(
            widthFactor: factor,
            heightFactor: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.item,
    required this.isExpense,
    required this.previousName,
    required this.onTap,
  });

  final InsightCategory item;
  final bool isExpense;
  final String previousName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final category = CategoryCatalog.byId(item.id);
    final before = item.previousAmount;
    final difference = before == null ? 0.0 : item.amount - before;
    final changed = difference.abs() >= 1000;
    final isGood = isExpense ? difference < 0 : difference > 0;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            CategoryAvatar(
              icon: category.icon,
              color: category.color,
              assetPath: category.assetPath,
              size: 46,
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          category.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: SakuColors.ink,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.15,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        SakuFormatters.rupiah(item.amount),
                        style: const TextStyle(
                          color: SakuColors.ink,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _Track(value: item.share, color: category.color),
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      Text('${(item.share * 100).round()}%', style: _noteStyle),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          before == null || !changed
                              ? ''
                              : '${difference > 0 ? 'Naik' : 'Turun'} '
                                    '${SakuFormatters.compactRupiah(difference.abs())} '
                                    'dari $previousName',
                          textAlign: TextAlign.right,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _noteStyle.copyWith(
                            color: isGood
                                ? SakuColors.positive
                                : SakuColors.warning,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static const _noteStyle = TextStyle(
    color: SakuColors.inkMuted,
    fontSize: 12.5,
    fontWeight: FontWeight.w600,
    fontFeatures: [FontFeature.tabularFigures()],
  );
}

class _RecentMonths extends StatelessWidget {
  const _RecentMonths({
    required this.filter,
    required this.provider,
    required this.onFilterChanged,
  });

  static const _monthCount = 6;

  final InsightDateFilter filter;
  final FinanceProvider provider;
  final ValueChanged<InsightDateFilter> onFilterChanged;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final thisMonth = DateTime(now.year, now.month);
    final selected = filter.isMonth ? filter.monthAnchor : null;
    final oldest = DateTime(now.year, now.month - _monthCount + 1);
    final last = selected == null || !selected.isBefore(oldest)
        ? thisMonth
        : selected;
    final all = MonthlyCashflowPoint.until(
      last,
      provider.transactions,
      count: _monthCount,
    );
    // Mulai dari bulan pertama yang tercatat. Deretan bulan kosong di depannya
    // hanya membuat grafiknya terlihat rusak.
    final first = all.indexWhere((p) => p.income > 0 || p.expense > 0);
    if (first < 0) return const SizedBox.shrink();
    final points = all.sublist(first);
    if (points.length == 1 && points.single.month == thisMonth) {
      return Padding(
        padding: const EdgeInsets.only(top: 34),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _SectionTitle('Bulan ke bulan'),
            Text(
              'Baru ${SakuFormatters.monthLongName(points.single.month.month)} '
              'yang tercatat. Mulai bulan depan, perbandingannya muncul di '
              'sini.',
              style: const TextStyle(
                color: SakuColors.inkMuted,
                fontSize: 13.5,
                height: 1.45,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }
    final active = points.where((p) => p.month == selected).firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 34),
        const _SectionTitle('Bulan ke bulan'),
        Wrap(
          spacing: 18,
          runSpacing: 6,
          children: [
            _LegendItem(
              color: SakuColors.positiveBright,
              label: active == null
                  ? 'Masuk'
                  : 'Masuk ${SakuFormatters.rupiah(active.income)}',
            ),
            _LegendItem(
              color: SakuColors.ink,
              label: active == null
                  ? 'Keluar'
                  : 'Keluar ${SakuFormatters.rupiah(active.expense)}',
            ),
          ],
        ),
        const SizedBox(height: 20),
        InsightMonthsChart(
          points: points,
          selectedMonth: selected,
          onSelected: (month) => onFilterChanged(
            InsightDateFilter.forMonth(month.year, month.month),
          ),
        ),
      ],
    );
  }
}

class _EmptyPeriod extends StatelessWidget {
  const _EmptyPeriod({required this.filter});

  final InsightDateFilter filter;

  @override
  Widget build(BuildContext context) {
    final includesToday = filter.matches(DateTime.now());
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 34),
      child: Column(
        children: [
          const RupiInteractiveMascot(
            width: 128,
            height: 114,
            mood: RupiMood.sleepy,
          ),
          const SizedBox(height: 18),
          Text(
            filter.preset == InsightPeriodPreset.allTime
                ? 'Belum ada catatan'
                : 'Belum ada catatan di ${filter.title}',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: SakuColors.ink,
              fontSize: 17,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            includesToday
                ? 'Catat satu transaksi, grafiknya langsung mulai terisi.'
                : 'Geser ke periode lain untuk melihat catatanmu.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: SakuColors.inkMuted,
              fontSize: 13.5,
              height: 1.4,
            ),
          ),
          if (includesToday) ...[
            const SizedBox(height: 20),
            PillButton(
              label: 'Catat sekarang',
              onPressed: () => TransactionCalculatorPage.open(context),
            ),
          ],
        ],
      ),
    );
  }
}

class _ReportDownloads extends StatefulWidget {
  const _ReportDownloads({required this.provider});

  final FinanceProvider provider;

  @override
  State<_ReportDownloads> createState() => _ReportDownloadsState();
}

class _ReportDownloadsState extends State<_ReportDownloads> {
  String? _busy;

  Future<void> _run(String name, Future<ExportResult> Function() export) async {
    if (_busy != null) return;
    setState(() => _busy = name);
    try {
      final result = await export();
      if (!mounted) return;
      SakuToast.show(
        context,
        title: 'Laporan $name siap',
        subtitle: result.fileName,
        icon: Icons.description_rounded,
      );
    } catch (_) {
      if (!mounted) return;
      SakuToast.warning(
        context,
        title: 'Laporan $name belum bisa dibuat',
        subtitle: 'Coba sekali lagi.',
      );
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _copyCsv() async {
    final csv = ReportExporter.buildCsvContent(
      transactions: widget.provider.transactions,
      walletsById: widget.provider.walletsById,
    );
    await Clipboard.setData(ClipboardData(text: csv));
    if (!mounted) return;
    SakuToast.show(context, title: 'CSV disalin', icon: Icons.copy_rounded);
  }

  @override
  Widget build(BuildContext context) {
    final provider = widget.provider;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionTitle('Unduh laporan'),
        FormGroup(
          children: [
            _DownloadRow(
              icon: Icons.table_chart_outlined,
              title: 'Excel',
              subtitle: 'Dompet, transaksi, tabungan, budget, dan tagihan',
              isBusy: _busy == 'Excel',
              onTap: () => _run('Excel', provider.exportToExcel),
            ),
            _DownloadRow(
              icon: Icons.description_outlined,
              title: 'CSV',
              subtitle: 'Semua transaksimu dalam satu tabel',
              isBusy: _busy == 'CSV',
              onTap: () => _run('CSV', provider.exportToCsv),
            ),
            _DownloadRow(
              icon: Icons.copy_rounded,
              title: 'Salin CSV',
              subtitle: 'Untuk ditempel ke aplikasi lain',
              onTap: _copyCsv,
            ),
          ],
        ),
      ],
    );
  }
}

class _DownloadRow extends StatelessWidget {
  const _DownloadRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.isBusy = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool isBusy;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: isBusy ? null : onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 13, 14, 13),
        child: Row(
          children: [
            Icon(icon, size: 19, color: SakuColors.inkSecondary),
            const SizedBox(width: 15),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: SakuColors.ink,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: SakuColors.inkMuted,
                      fontSize: 12.5,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            if (isBusy)
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: SakuColors.ink,
                ),
              )
            else
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: SakuColors.inkMuted,
              ),
          ],
        ),
      ),
    );
  }
}
