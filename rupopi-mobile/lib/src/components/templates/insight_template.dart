import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/insight_date_filter.dart';

import '../../data/transaction_model.dart';
import '../../data/wallet_model.dart';
import '../atoms/index.dart';
import '../organisms/index.dart';

enum InsightTab { statistics, history }

/// Dedicated minimalist Insight page unifying monthly Cashflow Analytics &
/// complete searchable Transaction History behind a sleek segmented switcher,
/// with interactive date/month range filtering anchored cleanly at the top.
class InsightTemplate extends StatelessWidget {
  const InsightTemplate({
    super.key,
    required this.activeTab,
    required this.onTabChanged,
    required this.dateFilter,
    required this.onDateFilterChanged,
    required this.transactions,
    required this.walletsById,
    required this.onDeleteTransaction,
  });

  final InsightTab activeTab;
  final ValueChanged<InsightTab> onTabChanged;
  final InsightDateFilter dateFilter;
  final ValueChanged<InsightDateFilter> onDateFilterChanged;
  final List<TransactionModel> transactions;
  final Map<String, WalletModel> walletsById;
  final ValueChanged<String> onDeleteTransaction;

  Future<void> _openDateFilterSheet(BuildContext context) async {
    final months = InsightDateFilter.recentMonths();

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: SakuColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: SakuColors.border,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Filter Rentang Waktu',
                  style: TextStyle(
                    color: SakuColors.ink,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Atur periode untuk statistik dan riwayat transaksi.',
                  style: TextStyle(
                    color: SakuColors.inkMuted,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 16),

                // Quick Presets
                const Text(
                  'RENTANG CEPAT',
                  style: TextStyle(
                    color: SakuColors.inkMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _FilterOptionChip(
                      label: 'Bulan Ini',
                      selected:
                          dateFilter.preset == InsightPeriodPreset.thisMonth,
                      onTap: () {
                        onDateFilterChanged(InsightDateFilter.thisMonth());
                        Navigator.of(ctx).pop();
                      },
                    ),
                    _FilterOptionChip(
                      label: '7 Hari Terakhir',
                      selected:
                          dateFilter.preset == InsightPeriodPreset.last7Days,
                      onTap: () {
                        onDateFilterChanged(InsightDateFilter.last7Days());
                        Navigator.of(ctx).pop();
                      },
                    ),
                    _FilterOptionChip(
                      label: '30 Hari Terakhir',
                      selected:
                          dateFilter.preset == InsightPeriodPreset.last30Days,
                      onTap: () {
                        onDateFilterChanged(InsightDateFilter.last30Days());
                        Navigator.of(ctx).pop();
                      },
                    ),
                    _FilterOptionChip(
                      label: '3 Bulan Terakhir',
                      selected:
                          dateFilter.preset == InsightPeriodPreset.last3Months,
                      onTap: () {
                        onDateFilterChanged(InsightDateFilter.last3Months());
                        Navigator.of(ctx).pop();
                      },
                    ),
                    _FilterOptionChip(
                      label: 'Semua Waktu',
                      selected:
                          dateFilter.preset == InsightPeriodPreset.allTime,
                      onTap: () {
                        onDateFilterChanged(const InsightDateFilter.allTime());
                        Navigator.of(ctx).pop();
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // Specific Month Picker
                const Text(
                  'PILIH BULAN',
                  style: TextStyle(
                    color: SakuColors.inkMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: months.map((m) {
                    return _FilterOptionChip(
                      label: SakuFormatters.monthLabel(m),
                      selected: dateFilter.isSameMonth(m),
                      onTap: () {
                        onDateFilterChanged(
                          InsightDateFilter.forMonth(m.year, m.month),
                        );
                        Navigator.of(ctx).pop();
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 18),

                // Custom Date Range Picker
                InkWell(
                  onTap: () async {
                    final now = DateTime.now();
                    final initialRange = (dateFilter.startDate != null &&
                            dateFilter.endDate != null)
                        ? DateTimeRange(
                            start: dateFilter.startDate!,
                            end: dateFilter.endDate!.isAfter(now)
                                ? now
                                : dateFilter.endDate!,
                          )
                        : DateTimeRange(
                            start: now.subtract(const Duration(days: 14)),
                            end: now,
                          );
                    final picked = await showDateRangePicker(
                      context: ctx,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(now.year + 1, 12, 31),
                      initialDateRange: initialRange,
                      helpText: 'Pilih Rentang Tanggal',
                      saveText: 'Terapkan',
                    );
                    if (picked != null && ctx.mounted) {
                      onDateFilterChanged(
                        InsightDateFilter.customRange(picked.start, picked.end),
                      );
                      Navigator.of(ctx).pop();
                    }
                  },
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 13,
                    ),
                    decoration: BoxDecoration(
                      color:
                          dateFilter.preset == InsightPeriodPreset.customRange
                              ? SakuColors.ink
                              : SakuColors.softSurface,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.date_range_rounded,
                          size: 18,
                          color: dateFilter.preset ==
                                  InsightPeriodPreset.customRange
                              ? SakuColors.lime
                              : SakuColors.ink,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Pilih Rentang Tanggal Kustom',
                                style: TextStyle(
                                  color: dateFilter.preset ==
                                          InsightPeriodPreset.customRange
                                      ? Colors.white
                                      : SakuColors.ink,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (dateFilter.preset ==
                                  InsightPeriodPreset.customRange)
                                Text(
                                  dateFilter.chipLabel,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: dateFilter.preset ==
                                  InsightPeriodPreset.customRange
                              ? Colors.white70
                              : SakuColors.inkMuted,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SakuColors.canvas,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Minimalist Top App Bar with Interactive Date/Month Filter Chip
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: Row(
                children: [
                  Tooltip(
                    message: 'Kembali',
                    child: Semantics(
                      button: true,
                      label: 'Kembali',
                      child: BouncyTap(
                        onTap: () => Navigator.of(context).maybePop(),
                        scaleDown: 0.9,
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: SakuColors.surface,
                            shape: BoxShape.circle,
                            border: Border.all(color: SakuColors.border),
                          ),
                          child: const Icon(
                            Icons.arrow_back_rounded,
                            size: 20,
                            color: SakuColors.ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const Expanded(
                    child: Text(
                      'Insight',
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: SakuColors.ink,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  Tooltip(
                    message: 'Filter rentang waktu',
                    child: Semantics(
                      button: true,
                      label: 'Filter rentang waktu',
                      child: BouncyTap(
                        onTap: () => _openDateFilterSheet(context),
                        scaleDown: 0.94,
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 132),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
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
                                size: 12.5,
                                color: SakuColors.ink,
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  dateFilter.chipLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: SakuColors.ink,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 2),
                              const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 15,
                                color: SakuColors.inkMuted,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Minimalist 2-Segment Switcher: Statistik | Riwayat
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: SakuColors.surface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: SakuColors.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _InsightSegmentButton(
                        label: 'Statistik',
                        icon: Icons.bar_chart_rounded,
                        selected: activeTab == InsightTab.statistics,
                        onTap: () => onTabChanged(InsightTab.statistics),
                      ),
                    ),
                    Expanded(
                      child: _InsightSegmentButton(
                        label: 'Riwayat',
                        icon: Icons.receipt_long_rounded,
                        selected: activeTab == InsightTab.history,
                        onTap: () => onTabChanged(InsightTab.history),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Active Tab Content (strictly top-aligned, never centered)
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOutCubic,
                layoutBuilder: (currentChild, previousChildren) {
                  return Stack(
                    alignment: Alignment.topCenter,
                    children: [
                      ...previousChildren,
                      ?currentChild,
                    ],
                  );
                },
                child: activeTab == InsightTab.statistics
                    ? SizedBox.expand(
                        key: ValueKey<String>(
                          'stats_${dateFilter.chipLabel}',
                        ),
                        child: SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          child: CashflowAnalyticsSection(
                            showHeader: false,
                            bottomPadding: 32,
                            dateFilter: dateFilter,
                          ),
                        ),
                      )
                    : SizedBox.expand(
                        key: ValueKey<String>(
                          'history_${dateFilter.chipLabel}',
                        ),
                        child: SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.only(top: 4),
                          child: TransactionsSheet(
                            transactions: transactions,
                            walletsById: walletsById,
                            onDeleteTransaction: onDeleteTransaction,
                            compactHomeMode: false,
                            bottomPadding: 32,
                          ),
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InsightSegmentButton extends StatelessWidget {
  const _InsightSegmentButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return BouncyTap(
      onTap: onTap,
      scaleDown: 0.96,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? SakuColors.ink : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? SakuColors.lime : SakuColors.inkMuted,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? Colors.white : SakuColors.inkMuted,
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterOptionChip extends StatelessWidget {
  const _FilterOptionChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return BouncyTap(
      onTap: onTap,
      scaleDown: 0.95,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? SakuColors.ink : SakuColors.softSurface,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : SakuColors.ink,
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
