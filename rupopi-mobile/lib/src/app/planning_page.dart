import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/back_navigation_controller.dart';

import '../components/atoms/index.dart';
import '../components/organisms/index.dart';
import '../components/providers/finance_provider.dart';
import '../components/templates/index.dart';

class PlanningPage extends StatefulWidget {
  const PlanningPage({
    super.key,
    required this.onNavigateToScanner,
    this.initialTab = PlanningTab.savings,
    this.backController,
  });

  final VoidCallback onNavigateToScanner;
  final PlanningTab initialTab;
  final BackInterceptController? backController;

  @override
  State<PlanningPage> createState() => _PlanningPageState();
}

class _PlanningPageState extends State<PlanningPage> {
  late PlanningTab _activeTab;
  final List<PlanningTab> _subTabHistory = <PlanningTab>[];

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTab;
    widget.backController?.attach(_handleBack);
  }

  @override
  void didUpdateWidget(covariant PlanningPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTab != widget.initialTab &&
        widget.initialTab != _activeTab) {
      _activeTab = widget.initialTab;
    }
    if (oldWidget.backController != widget.backController) {
      oldWidget.backController?.detach(_handleBack);
      widget.backController?.attach(_handleBack);
    }
  }

  @override
  void dispose() {
    widget.backController?.detach(_handleBack);
    super.dispose();
  }

  bool _handleBack() {
    if (_subTabHistory.isNotEmpty) {
      setState(() => _activeTab = _subTabHistory.removeLast());
      return true;
    }
    return false;
  }

  void _selectSubTab(PlanningTab tab) {
    if (tab == _activeTab) return;
    setState(() {
      if (_subTabHistory.isEmpty || _subTabHistory.last != _activeTab) {
        _subTabHistory.add(_activeTab);
      }
      _activeTab = tab;
    });
  }

  Future<void> _pickAllowanceDate(FinanceProvider finance) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: finance.nextAllowanceDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 180)),
    );
    if (picked != null) {
      await finance.setNextAllowanceDate(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceProvider>();

    return PlanningTemplate(
      activeTab: _activeTab,
      onTabChanged: _selectSubTab,
      totalSavingsCollected: finance.totalSavingsCollected,
      totalSavingsTarget: finance.totalSavingsTarget,
      safeToSpendSummary: finance.safeToSpendSummary,
      plannedPurchases: finance.activePlannedPurchases,
      tabAlertCounts: {
        PlanningTab.savings: finance.savingsAlertCount,
        PlanningTab.budgets: finance.budgetAlertCount,
        PlanningTab.bills: finance.billsAlertCount,
        PlanningTab.entrusted: finance.entrustedAlertCount,
      },
      onPickAllowanceDate: () => _pickAllowanceDate(finance),
      onTryFirstTap: () => TryFirstSimulatorPage.open(
        context,
        onContinueToScan: widget.onNavigateToScanner,
      ),
      onReplanTap: () => ReplanRecoveryPage.open(context),
      onFillBalancesTap: () => WalletBalancesPage.open(context),
      onScanPlannedPurchase: (item) {
        finance.setScannerDraft(
          ScannerPrefillDraft(
            title: item.title,
            categoryId: item.categoryId,
            expectedPrice: item.alternativePrice ?? item.price,
            plannedPurchaseId: item.id,
          ),
        );
        widget.onNavigateToScanner();
      },
      onDeletePlannedPurchase: finance.deletePlannedPurchase,
      linkedGoalForWishlist: finance.linkedSavingsGoalFor,
      onStartSavingWishlist: (item) async {
        final goal = await finance.startSavingForWishlist(item);
        if (!context.mounted) return;
        SakuToast.show(
          context,
          title: 'Wishlist Masuk ke Tabungan',
          subtitle: 'Target "${goal.title}" siap ditabung bareng Rupi',
          icon: Icons.savings_rounded,
        );
        await SavingsGoalPage.open(context, goal);
      },
      onOpenLinkedGoal: (goal) => SavingsGoalPage.open(context, goal),
      onShareGoalAchieved: (goal) =>
          SocialShareStudioPage.openGoalAchieved(context, goal: goal),
    );
  }
}
