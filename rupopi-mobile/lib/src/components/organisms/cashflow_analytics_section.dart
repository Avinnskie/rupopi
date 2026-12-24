import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../data/category_catalog.dart';
import '../../data/transaction_model.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/insight_date_filter.dart';
import 'package:sakuflow/src/lib/report_exporter.dart';
import '../atoms/index.dart';
import '../molecules/index.dart';
import '../providers/finance_provider.dart';

class CashflowAnalyticsSection extends StatefulWidget {
  const CashflowAnalyticsSection({
    super.key,
    this.showHeader = true,
    this.bottomPadding = 118,
    this.dateFilter,
  });

  final bool showHeader;
  final double bottomPadding;
  final InsightDateFilter? dateFilter;

  @override
  State<CashflowAnalyticsSection> createState() =>
      _CashflowAnalyticsSectionState();
}

class _CashflowAnalyticsSectionState extends State<CashflowAnalyticsSection> {
  bool _exportingCsv = false;
  bool _exportingExcel = false;
  int _touchedPieIndex = -1;

  Future<void> _exportCsv(FinanceProvider provider) async {
    setState(() => _exportingCsv = true);
    try {
      final res = await provider.exportToCsv(shareFile: true);
      if (!mounted) return;
      SakuToast.show(
        context,
        title: 'Export CSV Berhasil',
        subtitle: '${res.fileName} (${res.recordCount} transaksi)',
        icon: Icons.description_rounded,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Gagal export CSV: $e')));
    } finally {
      if (mounted) setState(() => _exportingCsv = false);
    }
  }

  Future<void> _exportExcel(FinanceProvider provider) async {
    setState(() => _exportingExcel = true);
    try {
      final res = await provider.exportToExcel(shareFile: true);
      if (!mounted) return;
      SakuToast.show(
        context,
        title: 'Export Excel Berhasil',
        subtitle: '${res.fileName} (5 sheet lengkap)',
        icon: Icons.table_chart_rounded,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Gagal export Excel: $e')));
    } finally {
      if (mounted) setState(() => _exportingExcel = false);
    }
  }

  Future<void> _copyCsv(FinanceProvider provider) async {
    final csv = ReportExporter.buildCsvContent(
      transactions: provider.transactions,
      walletsById: provider.walletsById,
    );
    await Clipboard.setData(ClipboardData(text: csv));
    if (!mounted) return;
    SakuToast.show(
      context,
      title: 'CSV Disalin ke Clipboard',
      icon: Icons.copy_rounded,
    );
  }

  List<MonthlyCashflowPoint> _build4MonthPoints(
    List<TransactionModel> allTransactions,
    DateTime anchorMonth,
  ) {
    final result = <MonthlyCashflowPoint>[];
    for (var i = 3; i >= 0; i--) {
      final m = DateTime(anchorMonth.year, anchorMonth.month - i, 1);
      double inc = 0;
      double exp = 0;
      for (final tx in allTransactions) {
        if (tx.isEntrusted) continue;
        if (tx.occurredAt.year == m.year && tx.occurredAt.month == m.month) {
          if (tx.type == TransactionType.income) inc += tx.amount;
          if (tx.isNetOutflow) exp += tx.amount;
        }
      }
      result.add(
        MonthlyCashflowPoint(
          year: m.year,
          month: m.month,
          label: SakuFormatters.monthShortName(m.month),
          income: inc,
          expense: exp,
        ),
      );
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    final activeFilter = widget.dateFilter;

    final filteredTx = activeFilter == null
        ? null
        : provider.transactions
            .where((tx) => activeFilter.matches(tx.occurredAt))
            .toList();

    final double periodIncome;
    final double totalMonthExpense;
    final double periodVoucherSavings;
    final int periodVoucherCount;
    final double periodSavingsRate;
    final Map<String, double> categorySpend;
    final List<MonthlyCashflowPoint> points;

    if (filteredTx == null) {
      periodIncome = provider.currentMonthIncome;
      totalMonthExpense = provider.currentMonthExpense;
      periodVoucherSavings = provider.currentMonthVoucherSavings;
      periodVoucherCount = provider.currentMonthVoucherCount;
      periodSavingsRate = provider.monthlySavingsRate;
      categorySpend = provider.currentMonthSpendByCategory;
      points = provider.cashflowLastMonths;
    } else {
      double inc = 0;
      double exp = 0;
      double sav = 0;
      double vSave = 0;
      int vCount = 0;
      final catMap = <String, double>{};
      for (final tx in filteredTx) {
        if (tx.type == TransactionType.income && !tx.isEntrusted) {
          inc += tx.amount;
        }
        if (tx.isNetOutflow) {
          exp += tx.amount;
          catMap[tx.categoryId] = (catMap[tx.categoryId] ?? 0) + tx.amount;
        }
        if (tx.type == TransactionType.savings) sav += tx.amount;
        if (tx.discountAmount > 0) {
          vSave += tx.discountAmount;
          vCount += 1;
        }
      }
      periodIncome = inc;
      totalMonthExpense = exp;
      periodVoucherSavings = vSave;
      periodVoucherCount = vCount;
      final savedOrNet = sav > 0 ? sav : (inc - exp).clamp(0.0, double.infinity);
      periodSavingsRate = inc > 0 ? ((savedOrNet / inc) * 100).clamp(0, 100) : 0;
      categorySpend = catMap;
      points = _build4MonthPoints(
        provider.transactions,
        activeFilter!.chartAnchorMonth,
      );
    }

    final periodHeading = activeFilter?.periodHeading ?? 'Bulan Ini';
    final sortedCategories = categorySpend.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final netCashflow = periodIncome - totalMonthExpense;

    final maxY = points.fold<double>(1000000, (prev, p) {
      final m = p.income > p.expense ? p.income : p.expense;
      return m > prev ? m : prev;
    });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top Airy KPI Strip
        Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            widget.showHeader ? 12 : 4,
            20,
            14,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.showHeader) ...[
                Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Analitik & Laporan',
                            style: TextStyle(
                              color: SakuColors.ink,
                              fontSize: 25,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.6,
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'Pantau arus kas bulanan & export laporan CSV / Excel',
                            style: TextStyle(
                              color: SakuColors.inkMuted,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    StatusBadge(
                      label: SakuFormatters.monthLabel(DateTime.now()),
                      color: SakuColors.cardBlueDeep,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              Row(
                children: [
                  Expanded(
                    child: MetricPillCard(
                      label: 'Pemasukan',
                      value: SakuFormatters.compactRupiah(periodIncome),
                      icon: Icons.south_west_rounded,
                      accentColor: SakuColors.positive,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: MetricPillCard(
                      label: 'Pengeluaran',
                      value: SakuFormatters.compactRupiah(totalMonthExpense),
                      icon: Icons.north_east_rounded,
                      accentColor: SakuColors.warning,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: MetricPillCard(
                      label: 'Arus Kas Bersih',
                      value: SakuFormatters.compactRupiah(netCashflow),
                      icon: Icons.trending_up_rounded,
                      accentColor: netCashflow >= 0
                          ? SakuColors.positive
                          : SakuColors.danger,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: MetricPillCard(
                      label: 'Rasio Menabung',
                      value: '${periodSavingsRate.toStringAsFixed(0)}%',
                      icon: Icons.savings_rounded,
                      accentColor: SakuColors.cardBlueDeep,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Voucher & Discount Savings Highlight Card
              GlassSurface(
                showMeshGlow: true,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                borderRadius: 22,
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: SakuColors.lime,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.local_offer_rounded,
                        size: 20,
                        color: SakuColors.ink,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Total Hemat Voucher $periodHeading',
                            style: const TextStyle(
                              color: SakuColors.inkMuted,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            SakuFormatters.rupiah(periodVoucherSavings),
                            style: const TextStyle(
                              color: SakuColors.ink,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          Text(
                            periodVoucherCount > 0
                                ? '$periodVoucherCount transaksi pakai promo, total sepanjang waktu ${SakuFormatters.compactRupiah(provider.totalAllTimeVoucherSavings)}'
                                : 'Scan struk ber-voucher untuk mulai lacak penghematanmu',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: SakuColors.inkMuted,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // Elevated White Analytics & Export Card
        Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, widget.bottomPadding),
          child: GlassSurface(
            padding: const EdgeInsets.all(18),
            borderRadius: 26,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Arus Kas 4 Bulan Terakhir',
                  style: TextStyle(
                    color: SakuColors.textOnLightPrimary,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                const Wrap(
                  spacing: 16,
                  runSpacing: 6,
                  children: [
                    _LegendDot(color: SakuColors.positive, label: 'Pemasukan'),
                    _LegendDot(
                      color: SakuColors.textOnLightPrimary,
                      label: 'Pengeluaran',
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Grouped Bar Chart
                Container(
                  height: 210,
                  padding: const EdgeInsets.fromLTRB(8, 16, 12, 8),
                  decoration: BoxDecoration(
                    color: SakuColors.lightSoftSurface,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: BarChart(
                    BarChartData(
                      maxY: maxY * 1.18,
                      barTouchData: BarTouchData(
                        enabled: true,
                        touchTooltipData: BarTouchTooltipData(
                          tooltipRoundedRadius: 14,
                          tooltipPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          tooltipMargin: 10,
                          maxContentWidth: 180,
                          fitInsideHorizontally: true,
                          fitInsideVertically: true,
                          getTooltipColor: (_) => SakuColors.ink,
                          tooltipBorder: BorderSide(
                            color: SakuColors.lime.withValues(alpha: 0.38),
                            width: 1,
                          ),
                          getTooltipItem: (group, groupIndex, rod, rodIndex) {
                            final point =
                                groupIndex >= 0 && groupIndex < points.length
                                ? points[groupIndex]
                                : null;
                            final isIncome = rodIndex == 0;
                            final kindLabel = isIncome
                                ? 'Pemasukan'
                                : 'Pengeluaran';
                            final header = point != null
                                ? '${point.label} - $kindLabel\n'
                                : '$kindLabel\n';
                            return BarTooltipItem(
                              header,
                              TextStyle(
                                color: isIncome
                                    ? SakuColors.lime
                                    : Colors.white.withValues(alpha: 0.78),
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                height: 1.35,
                              ),
                              children: [
                                TextSpan(
                                  text: SakuFormatters.rupiah(rod.toY),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        horizontalInterval: maxY / 3,
                        getDrawingHorizontalLine: (_) => const FlLine(
                          color: SakuColors.lightBorder,
                          strokeWidth: 1,
                        ),
                      ),
                      borderData: FlBorderData(show: false),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 48,
                            getTitlesWidget: (val, _) => Text(
                              SakuFormatters.compactRupiah(
                                val,
                              ).replaceAll('Rp ', ''),
                              style: const TextStyle(
                                color: SakuColors.textOnLightMuted,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            getTitlesWidget: (val, _) {
                              final idx = val.toInt();
                              if (idx < 0 || idx >= points.length) {
                                return const SizedBox.shrink();
                              }
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  points[idx].label,
                                  style: const TextStyle(
                                    color: SakuColors.textOnLightPrimary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      barGroups: List.generate(points.length, (i) {
                        final p = points[i];
                        return BarChartGroupData(
                          x: i,
                          barsSpace: 5,
                          barRods: [
                            BarChartRodData(
                              toY: p.income,
                              width: 14,
                              color: SakuColors.positive,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(6),
                              ),
                            ),
                            BarChartRodData(
                              toY: p.expense,
                              width: 14,
                              color: SakuColors.textOnLightPrimary,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(6),
                              ),
                            ),
                          ],
                        );
                      }),
                    ),
                  ),
                ),
                const SizedBox(height: 22),

                // Category Breakdown Donut Chart
                Text(
                  'Komposisi Pengeluaran $periodHeading',
                  style: const TextStyle(
                    color: SakuColors.textOnLightPrimary,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                if (sortedCategories.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: SakuColors.lightSoftSurface,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Center(
                      child: Text(
                        'Belum ada pengeluaran pada $periodHeading.',
                        style: const TextStyle(
                          color: SakuColors.textOnLightMuted,
                        ),
                      ),
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: SakuColors.lightSoftSurface,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Column(
                      children: [
                        SizedBox(
                          height: 185,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              PieChart(
                                PieChartData(
                                  pieTouchData: PieTouchData(
                                    touchCallback: (event, resp) {
                                      if (!event.isInterestedForInteractions ||
                                          resp == null ||
                                          resp.touchedSection == null) {
                                        setState(() => _touchedPieIndex = -1);
                                        return;
                                      }
                                      setState(() {
                                        _touchedPieIndex = resp
                                            .touchedSection!
                                            .touchedSectionIndex;
                                      });
                                    },
                                  ),
                                  sectionsSpace: 2.5,
                                  centerSpaceRadius: 52,
                                  sections: List.generate(
                                    sortedCategories.length,
                                    (i) {
                                      final entry = sortedCategories[i];
                                      final cat = CategoryCatalog.byId(
                                        entry.key,
                                      );
                                      final isTouched = i == _touchedPieIndex;
                                      return PieChartSectionData(
                                        value: entry.value,
                                        color: cat.color,
                                        radius: isTouched ? 34 : 28,
                                        showTitle: false,
                                      );
                                    },
                                  ),
                                ),
                              ),
                              Builder(
                                builder: (_) {
                                  final hasTouched =
                                      _touchedPieIndex >= 0 &&
                                      _touchedPieIndex <
                                          sortedCategories.length;
                                  final centerLabel = hasTouched
                                      ? CategoryCatalog.byId(
                                          sortedCategories[_touchedPieIndex]
                                              .key,
                                        ).label
                                      : 'Total';
                                  final centerValue = hasTouched
                                      ? sortedCategories[_touchedPieIndex].value
                                      : totalMonthExpense;
                                  return SizedBox(
                                    width: 92,
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          centerLabel,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            color: SakuColors.textOnLightMuted,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            SakuFormatters.compactRupiah(
                                              centerValue,
                                            ),
                                            style: const TextStyle(
                                              color:
                                                  SakuColors.textOnLightPrimary,
                                              fontSize: 15,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        ...sortedCategories.map((entry) {
                          final cat = CategoryCatalog.byId(entry.key);
                          final pct = totalMonthExpense > 0
                              ? ((entry.value / totalMonthExpense) * 100)
                                    .round()
                              : 0;
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            child: Row(
                              children: [
                                Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color: cat.color,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    cat.label,
                                    style: const TextStyle(
                                      color: SakuColors.textOnLightPrimary,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Text(
                                  '$pct%',
                                  style: const TextStyle(
                                    color: SakuColors.textOnLightMuted,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  SakuFormatters.rupiah(entry.value),
                                  style: const TextStyle(
                                    color: SakuColors.textOnLightPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                const SizedBox(height: 22),

                // Export Report Panel (CSV & Excel .xlsx)
                const Text(
                  'Export Laporan Keuangan',
                  style: TextStyle(
                    color: SakuColors.textOnLightPrimary,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Unduh atau bagikan ringkasan dompet, transaksi, tabungan, budget & tagihan.',
                  style: TextStyle(
                    color: SakuColors.textOnLightMuted,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: PillButton(
                        label: 'Export Excel',
                        icon: Icons.table_chart_rounded,
                        variant: PillButtonVariant.darkSolid,
                        isLoading: _exportingExcel,
                        onPressed: () => _exportExcel(provider),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: PillButton(
                        label: 'Export CSV',
                        icon: Icons.description_rounded,
                        variant: PillButtonVariant.light,
                        isLoading: _exportingCsv,
                        onPressed: () => _exportCsv(provider),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Center(
                  child: TextButton.icon(
                    onPressed: () => _copyCsv(provider),
                    icon: const Icon(
                      Icons.copy_rounded,
                      size: 16,
                      color: SakuColors.textOnLightMuted,
                    ),
                    label: const Text(
                      'Salin data CSV ke clipboard',
                      style: TextStyle(
                        color: SakuColors.inkMuted,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            color: SakuColors.textOnLightMuted,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
