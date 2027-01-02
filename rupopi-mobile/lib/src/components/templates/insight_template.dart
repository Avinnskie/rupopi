import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/insight_date_filter.dart';

import '../../data/transaction_model.dart';
import '../../data/wallet_model.dart';
import '../atoms/index.dart';
import '../molecules/index.dart';
import '../organisms/index.dart';

enum InsightTab { statistics, history }

/// Halaman Insight: statistik dan riwayat transaksi memakai satu periode yang
/// sama. Periodenya digeser dengan panah atau dipilih dari halaman periode.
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
    this.onShareRecap,
  });

  final InsightTab activeTab;
  final ValueChanged<InsightTab> onTabChanged;
  final InsightDateFilter dateFilter;
  final ValueChanged<InsightDateFilter> onDateFilterChanged;
  final List<TransactionModel> transactions;
  final Map<String, WalletModel> walletsById;
  final ValueChanged<String> onDeleteTransaction;
  final VoidCallback? onShareRecap;

  Future<void> _choosePeriod(BuildContext context) async {
    final picked = await InsightPeriodPage.open(context, dateFilter);
    if (picked != null) onDateFilterChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    // Kunci isi tetap sama saat periodenya digeser, supaya posisi gulir dan
    // pilihan grafik tidak kembali ke awal.
    return SakuPage(
      title: 'Insight',
      scrollable: false,
      trailing: onShareRecap == null
          ? RoundIconButton(
              icon: Icons.calendar_today_outlined,
              label: 'Pilih periode',
              onTap: () => _choosePeriod(context),
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                RoundIconButton(
                  icon: Icons.ios_share_rounded,
                  label: 'Bagikan rekap',
                  onTap: onShareRecap!,
                ),
                const SizedBox(width: 6),
                RoundIconButton(
                  icon: Icons.calendar_today_outlined,
                  label: 'Pilih periode',
                  onTap: () => _choosePeriod(context),
                ),
              ],
            ),
      header: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 6),
            child: _TabSwitcher(activeTab: activeTab, onChanged: onTabChanged),
          ),
          _PeriodStepper(
            filter: dateFilter,
            onChanged: onDateFilterChanged,
            onChoose: () => _choosePeriod(context),
          ),
        ],
      ),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        switchInCurve: Curves.easeOutCubic,
        layoutBuilder: (currentChild, previousChildren) => Stack(
          alignment: Alignment.topCenter,
          children: [...previousChildren, ?currentChild],
        ),
        child: SizedBox.expand(
          key: ValueKey(activeTab),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: activeTab == InsightTab.statistics
                ? InsightStatisticsSection(
                    filter: dateFilter,
                    onFilterChanged: onDateFilterChanged,
                  )
                : TransactionsSection(
                    transactions: transactions,
                    walletsById: walletsById,
                    onDeleteTransaction: onDeleteTransaction,
                    bottomPadding: 32 + MediaQuery.paddingOf(context).bottom,
                  ),
          ),
        ),
      ),
    );
  }
}

/// Panah ke periode sebelum dan sesudahnya, dengan nama periode di tengah.
class _PeriodStepper extends StatelessWidget {
  const _PeriodStepper({
    required this.filter,
    required this.onChanged,
    required this.onChoose,
  });

  final InsightDateFilter filter;
  final ValueChanged<InsightDateFilter> onChanged;
  final VoidCallback onChoose;

  @override
  Widget build(BuildContext context) {
    final previous = filter.shifted(-1);
    final next = filter.canMoveForward() ? filter.shifted(1) : null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 4),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Periode sebelumnya',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: previous == null ? null : () => onChanged(previous),
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Expanded(
            child: Semantics(
              button: true,
              hint: 'Pilih periode',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onChoose,
                child: SizedBox(
                  height: 48,
                  child: Center(
                    child: Text(
                      filter.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: SakuColors.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.25,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Periode berikutnya',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: next == null ? null : () => onChanged(next),
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
  }
}

class _TabSwitcher extends StatelessWidget {
  const _TabSwitcher({required this.activeTab, required this.onChanged});

  final InsightTab activeTab;
  final ValueChanged<InsightTab> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: SakuColors.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: SakuColors.border),
      ),
      child: Row(
        children: [
          for (final (tab, label, icon) in const [
            (InsightTab.statistics, 'Statistik', Icons.bar_chart_rounded),
            (InsightTab.history, 'Riwayat', Icons.receipt_long_rounded),
          ])
            Expanded(
              child: _TabButton(
                label: label,
                icon: icon,
                selected: tab == activeTab,
                onTap: () => onChanged(tab),
              ),
            ),
        ],
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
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
    return Semantics(
      button: true,
      selected: selected,
      child: BouncyTap(
        onTap: onTap,
        scaleDown: 0.96,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
          decoration: BoxDecoration(
            color: selected ? SakuColors.inkFill : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? SakuColors.rupi : SakuColors.inkMuted,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected ? Colors.white : SakuColors.inkMuted,
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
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
