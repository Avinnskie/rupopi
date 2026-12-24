import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/back_navigation_controller.dart';
import 'package:sakuflow/src/lib/formatters.dart';

import '../components/atoms/index.dart';
import '../components/organisms/index.dart';
import '../components/providers/index.dart';
import '../components/templates/index.dart';
import '../data/notification_model.dart';
import '../data/transaction_model.dart';
import 'all_menus_page.dart';
import 'insight_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.onNavigateTab,
    required this.onOpenPlanningTab,
    this.backController,
  });

  final ValueChanged<int> onNavigateTab;
  final ValueChanged<PlanningTab> onOpenPlanningTab;
  final BackInterceptController? backController;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  bool _obscureBalance = false;
  String? _selectedWalletId;

  @override
  void initState() {
    super.initState();
    widget.backController?.attach(_handleBack);
  }

  @override
  void didUpdateWidget(covariant HomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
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
    if (_selectedWalletId != null) {
      setState(() => _selectedWalletId = null);
      return true;
    }
    return false;
  }

  void _handleNotificationAction(RupopiNotificationAction action) {
    switch (action) {
      case RupopiNotificationAction.openQuickRecord:
        TransactionCalculatorSheet.show(
          context,
          initialType: TransactionType.expense,
          initialWalletId: _selectedWalletId,
        );
      case RupopiNotificationAction.openBills:
        widget.onOpenPlanningTab(PlanningTab.bills);
      case RupopiNotificationAction.openBudgets:
        widget.onOpenPlanningTab(PlanningTab.budgets);
      case RupopiNotificationAction.openSavings:
        widget.onOpenPlanningTab(PlanningTab.savings);
      case RupopiNotificationAction.openInsight:
        InsightPage.open(context, initialTab: InsightTab.statistics);
      case RupopiNotificationAction.none:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceProvider>();
    final auth = context.watch<AuthProvider>();
    final notifications = context.watch<NotificationProvider>();

    final topCats = finance.currentMonthSpendByCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final visibleTransactions = _selectedWalletId == null
        ? finance.transactions
        : finance.transactions
              .where(
                (t) =>
                    t.walletId == _selectedWalletId ||
                    t.destinationWalletId == _selectedWalletId,
              )
              .toList();

    final weeklyInsight = finance.weeklyCheckInInsight;
    final loggingStreak = finance.loggingStreak;

    return HomeTemplate(
      userName: auth.displayName,
      avatarLocalPath: auth.localAvatarPath,
      avatarPhotoUrl: auth.remotePhotoUrl,
      onAvatarTap: () => widget.onNavigateTab(4),
      isCloudSynced: auth.isSignedInCloud,
      totalBalance: finance.totalBalance,
      monthlyIncome: finance.currentMonthIncome,
      monthlyExpense: finance.currentMonthExpense,
      totalAllExpense: finance.totalAllTimeExpense,
      totalSavings: finance.totalSavingsCollected,
      totalSavingsTarget: finance.totalSavingsTarget,
      savingsGoals: finance.savingsGoals,
      budgets: finance.currentMonthBudgets,
      spendByCategory: finance.currentMonthSpendByCategory,
      billsDebts: finance.billsDebts,
      safeToSpendSummary: finance.safeToSpendSummary,
      monthlyVoucherSavings: finance.currentMonthVoucherSavings,
      loggingStreak: loggingStreak,
      weeklyCheckInInsight: weeklyInsight,
      obscureBalance: _obscureBalance,
      wallets: finance.wallets,
      selectedWalletId: _selectedWalletId,
      walletsById: finance.walletsById,
      transactions: visibleTransactions,
      topExpenseCategoryIds: topCats.map((e) => e.key).toList(),
      alertCount: notifications.unreadCount > 0
          ? notifications.unreadCount
          : finance.activeAlerts.length,
      onSelectWalletFilter: (id) => setState(() => _selectedWalletId = id),
      onToggleObscure: () => setState(() => _obscureBalance = !_obscureBalance),
      onAlertsTap: () => NotificationCenterSheet.show(
        context,
        onAction: _handleNotificationAction,
      ),
      onAddIncomeTap: () => TransactionCalculatorSheet.show(
        context,
        initialType: TransactionType.income,
        initialWalletId: _selectedWalletId,
      ),
      onQuickExpenseTap: () => TransactionCalculatorSheet.show(
        context,
        initialType: TransactionType.expense,
        initialWalletId: _selectedWalletId,
      ),
      onSavingsTap: () => widget.onOpenPlanningTab(PlanningTab.savings),
      onMoreMenusTap: () => AllMenusPage.open(
        context,
        onIsiSaldo: () => TransactionCalculatorSheet.show(
          context,
          initialType: TransactionType.income,
          initialWalletId: _selectedWalletId,
        ),
        onCatat: () => TransactionCalculatorSheet.show(
          context,
          initialType: TransactionType.expense,
          initialWalletId: _selectedWalletId,
        ),
        onTransfer: () => TransactionCalculatorSheet.show(
          context,
          initialType: TransactionType.transfer,
          initialWalletId: _selectedWalletId,
        ),
        onPindaiStruk: () => widget.onNavigateTab(2),
        onCatatSuara: () => VoiceExpenseSheet.show(
          context,
          initialWalletId: _selectedWalletId,
        ),
        onOpenPlanningTab: widget.onOpenPlanningTab,
        onCobaDulu: () => TryFirstSimulatorSheet.show(
          context,
          onContinueToScan: () => widget.onNavigateTab(2),
        ),
        onSusunUlang: () => ReplanRecoverySheet.show(context),
        onPengingat: () => NotificationCenterSheet.show(
          context,
          initialTab: NotificationCenterTab.settings,
          onAction: _handleNotificationAction,
        ),
        onDompet: () => widget.onNavigateTab(3),
        onRiwayat: () => InsightPage.open(
          context,
          initialTab: InsightTab.history,
        ),
        onInsight: () => InsightPage.open(
          context,
          initialTab: InsightTab.statistics,
        ),
        onProfil: () => widget.onNavigateTab(4),
      ),
      onWalletsTap: () => widget.onNavigateTab(3),
      onInsightTap: () => InsightPage.open(
        context,
        initialTab: InsightTab.statistics,
      ),
      onViewAllHistoryTap: () => InsightPage.open(
        context,
        initialTab: InsightTab.history,
      ),
      onSpendingCardTap: () => InsightPage.open(
        context,
        initialTab: InsightTab.statistics,
      ),
      onStreakTap: () => StreakDetailSheet.show(
        context,
        streak: loggingStreak,
        onLogNow: () => TransactionCalculatorSheet.show(
          context,
          initialType: TransactionType.expense,
          initialWalletId: _selectedWalletId,
        ),
      ),
      onTryFirstTap: () => TryFirstSimulatorSheet.show(
        context,
        onContinueToScan: () => widget.onNavigateTab(2),
      ),
      onReplanTap: () => ReplanRecoverySheet.show(context),
      onDismissCheckIn: () async {
        if (weeklyInsight == null) return;
        await finance.dismissWeeklyCheckIn(weeklyInsight.weekKey);
        if (!context.mounted) return;
        SakuToast.show(
          context,
          title: 'Ditandai Kejadian Sekali Saja',
          subtitle: 'Rencana bulan ini tetap sama',
          icon: Icons.check_rounded,
        );
      },
      onAdoptCheckIn: () async {
        if (weeklyInsight == null) return;
        await finance.adoptWeeklyCheckInPlan(weeklyInsight);
        if (!context.mounted) return;
        SakuToast.show(
          context,
          title: 'Budget ${weeklyInsight.categoryLabel} Diperbarui',
          subtitle:
              'Patokan baru ${SakuFormatters.rupiah(weeklyInsight.suggestedNextMonthlyBudget)}/bulan',
          icon: Icons.auto_awesome_rounded,
        );
      },
      onDeleteTransaction: finance.deleteTransaction,
      onRefresh: finance.syncNow,
    );
  }
}
