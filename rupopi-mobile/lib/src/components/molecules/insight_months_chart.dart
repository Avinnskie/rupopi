import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/insight_summary.dart';

/// Uang masuk dan keluar beberapa bulan terakhir. Satu bulan bisa diketuk
/// untuk langsung membuka rinciannya.
class InsightMonthsChart extends StatelessWidget {
  const InsightMonthsChart({
    super.key,
    required this.points,
    required this.selectedMonth,
    required this.onSelected,
  });

  final List<MonthlyCashflowPoint> points;
  final DateTime? selectedMonth;
  final ValueChanged<DateTime> onSelected;

  static const _plotHeight = 118.0;

  @override
  Widget build(BuildContext context) {
    final highest = points.fold<double>(
      1,
      (top, p) => math.max(top, math.max(p.income, p.expense)),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final point in points)
          Expanded(
            child: _MonthColumn(
              point: point,
              highest: highest,
              selected: selectedMonth == point.month,
              dimmed: selectedMonth != null,
              onTap: () {
                HapticFeedback.selectionClick();
                onSelected(point.month);
              },
            ),
          ),
      ],
    );
  }
}

class _MonthColumn extends StatelessWidget {
  const _MonthColumn({
    required this.point,
    required this.highest,
    required this.selected,
    required this.dimmed,
    required this.onTap,
  });

  final MonthlyCashflowPoint point;
  final double highest;
  final bool selected;
  final bool dimmed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final faded = dimmed && !selected;
    return Semantics(
      button: true,
      selected: selected,
      label:
          '${SakuFormatters.monthLongLabel(point.month)}, '
          'masuk ${SakuFormatters.rupiah(point.income)}, '
          'keluar ${SakuFormatters.rupiah(point.expense)}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          children: [
            SizedBox(
              height: InsightMonthsChart._plotHeight,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _bar(point.income, SakuColors.positiveBright, faded),
                  const SizedBox(width: 3),
                  _bar(point.expense, SakuColors.ink, faded),
                ],
              ),
            ),
            const SizedBox(height: 8),
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
              decoration: BoxDecoration(
                color: selected ? SakuColors.rupi : Colors.transparent,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                SakuFormatters.monthShortName(point.month.month),
                style: TextStyle(
                  color: selected
                      ? SakuColors.onRupi
                      : SakuColors.inkMuted,
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bar(double value, Color color, bool faded) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      width: 13,
      height: value <= 0
          ? 2
          : math.max(4, InsightMonthsChart._plotHeight * value / highest),
      decoration: BoxDecoration(
        color: value <= 0
            ? SakuColors.border
            : color.withValues(alpha: faded ? 0.32 : 1),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
      ),
    );
  }
}
