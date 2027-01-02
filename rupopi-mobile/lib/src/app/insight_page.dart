import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/insight_date_filter.dart';
import 'package:sakuflow/src/lib/product_analytics.dart';

import '../components/organisms/index.dart';
import '../components/providers/finance_provider.dart';
import '../components/templates/index.dart';

class InsightPage extends StatefulWidget {
  const InsightPage({
    super.key,
    this.initialTab = InsightTab.statistics,
    this.initialFilter,
  });

  final InsightTab initialTab;

  /// Kosong berarti bulan ini.
  final InsightDateFilter? initialFilter;

  static Future<void> open(
    BuildContext context, {
    InsightTab initialTab = InsightTab.statistics,
    InsightDateFilter? initialFilter,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) =>
            InsightPage(initialTab: initialTab, initialFilter: initialFilter),
      ),
    );
  }

  @override
  State<InsightPage> createState() => _InsightPageState();
}

class _InsightPageState extends State<InsightPage> {
  late InsightTab _activeTab;
  late InsightDateFilter _dateFilter;

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTab;
    _dateFilter = widget.initialFilter ?? InsightDateFilter.thisMonth();
    ProductAnalytics.instance.log(
      ProductEvent.financialInsightViewed(module: _activeTab.name),
    );
  }

  void _onDateFilterChanged(InsightDateFilter filter) {
    setState(() => _dateFilter = filter);
  }

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceProvider>();
    final filteredTransactions = finance.transactions
        .where((tx) => _dateFilter.matches(tx.occurredAt))
        .toList();

    return InsightTemplate(
      activeTab: _activeTab,
      onTabChanged: (tab) => setState(() => _activeTab = tab),
      dateFilter: _dateFilter,
      onDateFilterChanged: _onDateFilterChanged,
      transactions: filteredTransactions,
      walletsById: finance.walletsById,
      onDeleteTransaction: finance.deleteTransaction,
      onShareRecap: () => SocialShareStudioPage.openSpendingRecap(
        context,
        finance: finance,
        filter: _dateFilter,
      ),
    );
  }
}
