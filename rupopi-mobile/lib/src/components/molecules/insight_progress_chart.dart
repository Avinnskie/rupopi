import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/insight_summary.dart';

extension InsightMetricStyle on InsightMetric {
  String get label => switch (this) {
    InsightMetric.expense => 'Pengeluaran',
    InsightMetric.income => 'Pemasukan',
    InsightMetric.remaining => 'Sisa',
  };

  /// Warna mengikuti maknanya di seluruh Insight: tinta untuk uang keluar,
  /// hijau untuk uang masuk, biru untuk sisanya.
  Color get color => switch (this) {
    InsightMetric.expense => SakuColors.ink,
    InsightMetric.income => SakuColors.positiveBright,
    InsightMetric.remaining => SakuColors.banknoteDeep,
  };

  Color get wash => switch (this) {
    InsightMetric.expense => SakuColors.rupi,
    InsightMetric.income => SakuColors.cardMint,
    InsightMetric.remaining => SakuColors.banknote,
  };
}

/// Garis yang bertambah dari hari ke hari, ditemani garis abu-abu periode
/// sebelumnya. Geser jari di atasnya untuk membaca satu hari.
class InsightProgressChart extends StatelessWidget {
  const InsightProgressChart({
    super.key,
    required this.summary,
    required this.metric,
    this.height = 196,
  });

  final InsightSummary summary;
  final InsightMetric metric;
  final double height;

  static const Color previousColor = AdaptiveColor(0xFFC9C1CF, 0xFF655B70);

  @override
  Widget build(BuildContext context) {
    final days = summary.totalDays;
    final current = summary.series(metric);
    final previous = summary
        .previousSeries(metric)
        ?.take(days)
        .toList(growable: false);
    final values = [0.0, ...current, ...?previous];
    final (minY, maxY, step) = niceAxis(
      values.reduce(math.min),
      values.reduce(math.max),
    );
    final labels = _dayLabels(days);

    return Semantics(
      label:
          '${metric.label} ${summary.filter.title}, '
          '${SakuFormatters.rupiah(summary.total(metric))}',
      excludeSemantics: true,
      child: SizedBox(
        height: height,
        child: LineChart(
          LineChartData(
            minX: 0,
            maxX: math.max(1, days - 1).toDouble(),
            minY: minY,
            maxY: maxY,
            clipData: const FlClipData.none(),
            borderData: FlBorderData(show: false),
            gridData: FlGridData(
              drawVerticalLine: false,
              horizontalInterval: step,
              getDrawingHorizontalLine: (value) => FlLine(
                color: value == 0
                    ? const AdaptiveColor(0xFFDDD6DF, 0xFF574E61)
                    : SakuColors.border,
                strokeWidth: 1,
              ),
            ),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 40,
                  interval: step,
                  // Lebar sumbunya tetap, jadi "600rb" mengecil saat hurufnya
                  // diperbesar, bukan patah menjadi dua baris.
                  getTitlesWidget: (value, _) => FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      SakuFormatters.axisRupiah(value),
                      style: _axisStyle,
                    ),
                  ),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 26,
                  interval: 1,
                  getTitlesWidget: (value, meta) {
                    final index = value.round();
                    if (value != index || !labels.contains(index)) {
                      return const SizedBox.shrink();
                    }
                    final date = summary.dateAt(index);
                    return SideTitleWidget(
                      meta: meta,
                      space: 9,
                      fitInside: SideTitleFitInsideData.fromTitleMeta(
                        meta,
                        distanceFromEdge: 0,
                      ),
                      child: Text(
                        days <= 31
                            ? '${date.day}'
                            : SakuFormatters.dayMonth(date),
                        style: _axisStyle,
                      ),
                    );
                  },
                ),
              ),
            ),
            lineTouchData: _touch(previous != null),
            lineBarsData: [
              if (previous != null)
                LineChartBarData(
                  spots: _spots(previous),
                  color: previousColor,
                  barWidth: 2,
                  isStrokeCapRound: true,
                  dotData: const FlDotData(show: false),
                ),
              LineChartBarData(
                spots: _spots(current),
                color: metric.color,
                barWidth: 2.6,
                isStrokeCapRound: true,
                isStrokeJoinRound: true,
                dotData: FlDotData(
                  checkToShowDot: (spot, _) => spot.x == current.length - 1,
                  getDotPainter: (_, _, _, _) => _dot(5),
                ),
                belowBarData: BarAreaData(
                  show: true,
                  cutOffY: 0,
                  applyCutOffY: true,
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      metric.wash.withValues(alpha: 0.30),
                      metric.wash.withValues(alpha: 0.03),
                    ],
                  ),
                ),
              ),
            ],
          ),
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
        ),
      ),
    );
  }

  static const _axisStyle = TextStyle(
    color: SakuColors.inkMuted,
    fontSize: 11,
    fontWeight: FontWeight.w500,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  FlDotPainter _dot(double radius) => FlDotCirclePainter(
    radius: radius,
    color: metric.color,
    strokeWidth: 2.5,
    strokeColor: SakuColors.surface,
  );

  static List<FlSpot> _spots(List<double> values) => [
    for (final (i, value) in values.indexed) FlSpot(i.toDouble(), value),
  ];

  LineTouchData _touch(bool hasPrevious) {
    final currentBar = hasPrevious ? 1 : 0;
    return LineTouchData(
      touchSpotThreshold: 24,
      getTouchedSpotIndicator: (bar, indexes) => [
        for (final _ in indexes)
          TouchedSpotIndicatorData(
            const FlLine(color: SakuColors.inkMuted, strokeWidth: 1),
            FlDotData(
              getDotPainter: (_, _, data, _) => data.color == previousColor
                  ? FlDotCirclePainter(
                      radius: 3.5,
                      color: previousColor,
                      strokeWidth: 2,
                      strokeColor: SakuColors.surface,
                    )
                  : _dot(5),
            ),
          ),
      ],
      touchTooltipData: LineTouchTooltipData(
        getTooltipColor: (_) => SakuColors.inkFill,
        tooltipRoundedRadius: 14,
        tooltipPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        maxContentWidth: 220,
        fitInsideHorizontally: true,
        fitInsideVertically: true,
        getTooltipItems: (spots) => [
          for (final (i, spot) in spots.indexed)
            LineTooltipItem(
              i == 0
                  ? '${SakuFormatters.dayMonth(summary.dateAt(spot.spotIndex))}\n'
                  : '',
              _tooltipStyle.copyWith(color: SakuColors.rupi),
              textAlign: TextAlign.left,
              children: [
                TextSpan(
                  text: spot.barIndex == currentBar
                      ? SakuFormatters.rupiah(spot.y)
                      : '${summary.previousName} ${SakuFormatters.rupiah(spot.y)}',
                  style: spot.barIndex == currentBar
                      ? _tooltipStyle.copyWith(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        )
                      : _tooltipStyle.copyWith(
                          color: Colors.white.withValues(alpha: 0.72),
                        ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  static const _tooltipStyle = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    height: 1.45,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static Set<int> _dayLabels(int days) {
    if (days <= 8) return {for (var i = 0; i < days; i++) i};
    if (days <= 31) {
      return {0, 7, 14, 21, if (days > 27) days - 1};
    }
    return {for (var i = 0; i < 4; i++) (i * (days - 1) / 3).round()};
  }

  /// Batas sumbu dan jaraknya dalam angka bulat, supaya labelnya tidak
  /// bertumpuk.
  static (double, double, double) niceAxis(double low, double high) {
    final range = high - low;
    if (range <= 0) return (0, 100000, 50000);
    final rough = range / 3;
    final magnitude = math
        .pow(10, (math.log(rough) / math.ln10).floor())
        .toDouble();
    final step =
        [
          1.0,
          2.0,
          2.5,
          5.0,
          10.0,
        ].firstWhere((m) => m * magnitude >= rough, orElse: () => 10) *
        magnitude;
    return (
      (low / step).floorToDouble() * step,
      (high / step).ceilToDouble() * step,
      step,
    );
  }
}
