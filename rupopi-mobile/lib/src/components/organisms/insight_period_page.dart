import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/insight_date_filter.dart';

import '../molecules/index.dart';

/// Halaman memilih periode Insight: rentang cepat, bulan tertentu, atau
/// tanggal bebas. Pilihannya langsung dikembalikan ke halaman sebelumnya.
class InsightPeriodPage extends StatefulWidget {
  const InsightPeriodPage({super.key, required this.current});

  final InsightDateFilter current;

  static Future<InsightDateFilter?> open(
    BuildContext context,
    InsightDateFilter current,
  ) => SakuPage.open<InsightDateFilter>(
    context,
    (_) => InsightPeriodPage(current: current),
  );

  @override
  State<InsightPeriodPage> createState() => _InsightPeriodPageState();
}

class _InsightPeriodPageState extends State<InsightPeriodPage> {
  late int _year =
      (widget.current.isMonth ? widget.current.startDate : null)?.year ??
      DateTime.now().year;

  void _pick(InsightDateFilter filter) {
    HapticFeedback.selectionClick();
    Navigator.of(context).pop(filter);
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = widget.current.startDate;
    final end = widget.current.endDate;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: start != null && end != null && !start.isAfter(today)
          ? DateTimeRange(start: start, end: end.isAfter(today) ? today : end)
          : DateTimeRange(
              start: today.subtract(const Duration(days: 14)),
              end: today,
            ),
      helpText: 'Pilih Rentang Tanggal',
      saveText: 'Terapkan',
    );
    if (picked == null || !mounted) return;
    _pick(InsightDateFilter.customRange(picked.start, picked.end));
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final current = widget.current;
    final quick = [
      InsightDateFilter.thisMonth(),
      InsightDateFilter.last7Days(),
      InsightDateFilter.last30Days(),
      InsightDateFilter.last3Months(),
      const InsightDateFilter.allTime(),
    ];

    return SakuPage(
      title: 'Pilih Periode',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const FieldLabel('Rentang cepat'),
          FormGroup(
            indent: 16,
            children: [
              for (final filter in quick)
                _OptionRow(
                  label: filter.periodHeading,
                  note: filter.startDate == null
                      ? 'Sejak catatan pertama'
                      : '${SakuFormatters.dayMonth(filter.startDate!)} - '
                            '${SakuFormatters.dayMonth(filter.endDate!)}',
                  selected: filter.preset == current.preset,
                  onTap: () => _pick(filter),
                ),
            ],
          ),
          const SizedBox(height: 28),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Pilih bulan',
                  style: TextStyle(
                    color: SakuColors.inkSecondary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Tahun sebelumnya',
                onPressed: _year > 2020 ? () => setState(() => _year--) : null,
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Text(
                '$_year',
                style: const TextStyle(
                  color: SakuColors.ink,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              IconButton(
                tooltip: 'Tahun berikutnya',
                onPressed: _year < now.year
                    ? () => setState(() => _year++)
                    : null,
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          const SizedBox(height: 4),
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 1.75,
            padding: EdgeInsets.zero,
            children: [
              for (var month = 1; month <= 12; month++)
                _MonthCell(
                  month: DateTime(_year, month),
                  selected: current.isSameMonth(DateTime(_year, month)),
                  enabled: !DateTime(_year, month).isAfter(now),
                  onTap: () => _pick(InsightDateFilter.forMonth(_year, month)),
                ),
            ],
          ),
          const SizedBox(height: 28),
          const FieldLabel('Tanggal bebas'),
          FormGroup(
            children: [
              FormValueRow(
                icon: Icons.date_range_rounded,
                label: 'Dari tanggal sampai tanggal',
                value: current.preset == InsightPeriodPreset.customRange
                    ? current.title
                    : 'Pilih rentang tanggal',
                isPlaceholder:
                    current.preset != InsightPeriodPreset.customRange,
                onTap: _pickCustomRange,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OptionRow extends StatelessWidget {
  const _OptionRow({
    required this.label,
    required this.note,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String note;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: SakuColors.ink,
                      fontSize: 14.5,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    note,
                    style: const TextStyle(
                      color: SakuColors.inkMuted,
                      fontSize: 13,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            RadioMark(selected: selected),
          ],
        ),
      ),
    );
  }
}

class _MonthCell extends StatelessWidget {
  const _MonthCell({
    required this.month,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final DateTime month;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: enabled,
      selected: selected,
      label: SakuFormatters.monthLongLabel(month),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onTap : null,
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? SakuColors.inkFill : SakuColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? SakuColors.ink
                  : enabled
                  ? SakuColors.border
                  : Colors.transparent,
            ),
          ),
          child: Text(
            SakuFormatters.monthShortName(month.month),
            style: TextStyle(
              color: selected
                  ? Colors.white
                  : enabled
                  ? SakuColors.ink
                  : SakuColors.inkMuted.withValues(alpha: 0.45),
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
