import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_platform.dart';
import 'package:sakuflow/src/lib/feature_environment.dart';
import 'package:sakuflow/src/lib/product_analytics.dart';
import '../components/molecules/pro_feature_gate_sheet.dart';
import '../components/organisms/notification_auto_capture_page.dart';
import '../components/organisms/split_bill_page.dart';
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
    ProductAnalytics.instance.log(ProductEvent.safeToSpendViewed());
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

  /// Saldo awal tidak dicatat sebagai pemasukan, supaya laporan bulan ini
  /// tidak melonjak. Kalau dompetnya sudah dipakai lalu habis, yang dibutuhkan
  /// justru mencatat uang masuk.
  void _fillBalance() {
    final finance = context.read<FinanceProvider>();
    final isStillNew =
        finance.unfilledWallets.isNotEmpty || finance.transactions.isEmpty;
    if (isStillNew && finance.activeWallets.isNotEmpty) {
      WalletBalancesPage.open(context);
    } else {
      TransactionCalculatorPage.open(
        context,
        initialType: TransactionType.income,
        initialWalletId: _selectedWalletId,
      );
    }
  }

  /// Pindah tab selalu menutup halaman yang masih terbuka di atas Beranda.
  void _goToTab(int index) {
    Navigator.of(context).popUntil((route) => route.isFirst);
    widget.onNavigateTab(index);
  }

  void _goToPlanning(PlanningTab tab) {
    Navigator.of(context).popUntil((route) => route.isFirst);
    widget.onOpenPlanningTab(tab);
  }

  void _handleNotificationAction(RupopiNotificationAction action) {
    switch (action) {
      case RupopiNotificationAction.openVoice:
        VoiceExpensePage.open(context, initialWalletId: _selectedWalletId);
      case RupopiNotificationAction.openQuickRecord:
        TransactionCalculatorPage.open(
          context,
          initialType: TransactionType.expense,
          initialWalletId: _selectedWalletId,
        );
      case RupopiNotificationAction.openBills:
        _goToPlanning(PlanningTab.bills);
      case RupopiNotificationAction.openBudgets:
        _goToPlanning(PlanningTab.budgets);
      case RupopiNotificationAction.openSavings:
        _goToPlanning(PlanningTab.savings);
      case RupopiNotificationAction.openInsight:
        InsightPage.open(context, initialTab: InsightTab.statistics);
      case RupopiNotificationAction.openHome:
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
      onAvatarTap: () => _goToTab(4),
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
      onAlertsTap: () => NotificationCenterPage.open(
        context,
        onAction: _handleNotificationAction,
      ),
      onAddIncomeTap: () => TransactionCalculatorPage.open(
        context,
        initialType: TransactionType.income,
        initialWalletId: _selectedWalletId,
      ),
      onFillBalanceTap: _fillBalance,
      onQuickExpenseTap: () => TransactionCalculatorPage.open(
        context,
        initialType: TransactionType.expense,
        initialWalletId: _selectedWalletId,
      ),
      onSavingsTap: () => _goToPlanning(PlanningTab.savings),
      onMoreMenusTap: () => AllMenusPage.open(
        context,
        onIsiSaldo: () => TransactionCalculatorPage.open(
          context,
          initialType: TransactionType.income,
          initialWalletId: _selectedWalletId,
        ),
        onCatat: () => TransactionCalculatorPage.open(
          context,
          initialType: TransactionType.expense,
          initialWalletId: _selectedWalletId,
        ),
        onTransfer: () => TransactionCalculatorPage.open(
          context,
          initialType: TransactionType.transfer,
          initialWalletId: _selectedWalletId,
        ),
        onPindaiStruk: () => _goToTab(2),
        onCatatSuara: () => VoiceExpensePage.open(
          context,
          initialWalletId: _selectedWalletId,
        ),
        onSplitBill: () {
          final flags = context.read<FeatureFlagProvider?>();
          final tier = context.read<AuthProvider>().planTier;
          final access = flags != null
              ? flags.access(RupopiFeature.splitBillBasic, accountTier: tier)
              : RupopiFeatureEnvironment.current.evaluate(
                  RupopiFeature.splitBillBasic,
                  tier: tier,
                );
          if (!access.isAllowed) {
            ProFeatureGateSheet.show(context, access: access);
            return;
          }
          SplitBillPage.open(context);
        },
        onAutoCaptureNotif: AppPlatform.isWeb
            ? null
            : () {
                final flags = context.read<FeatureFlagProvider?>();
                final tier = context.read<AuthProvider>().planTier;
                final access = flags != null
                    ? flags.access(
                        RupopiFeature.notificationAutoCapture,
                        accountTier: tier,
                      )
                    : RupopiFeatureEnvironment.current.evaluate(
                        RupopiFeature.notificationAutoCapture,
                        tier: tier,
                      );
                if (!access.isEnvironmentEnabled) return;
                NotificationAutoCapturePage.open(context);
              },
        onOpenPlanningTab: _goToPlanning,
        onCobaDulu: () => TryFirstSimulatorPage.open(
          context,
          onContinueToScan: () => _goToTab(2),
        ),
        onSusunUlang: () => ReplanRecoveryPage.open(context),
        onTargetBaru: () => SavingsGoalFormPage.open(context),
        onPengingat: AppPlatform.isWeb
            ? null
            : () => NotificationCenterPage.open(
                context,
                initialTab: NotificationCenterTab.settings,
                onAction: _handleNotificationAction,
              ),
        onDompet: () => _goToTab(3),
        onRiwayat: () => InsightPage.open(
          context,
          initialTab: InsightTab.history,
        ),
        onInsight: () => InsightPage.open(
          context,
          initialTab: InsightTab.statistics,
        ),
        onProfil: () => _goToTab(4),
      ),
      onWalletsTap: () => _goToTab(3),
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
      onStreakTap: () => StreakDetailPage.open(
        context,
        streak: loggingStreak,
        onLogNow: () => TransactionCalculatorPage.open(
          context,
          initialType: TransactionType.expense,
          initialWalletId: _selectedWalletId,
        ),
      ),
      onTryFirstTap: () => TryFirstSimulatorPage.open(
        context,
        onContinueToScan: () => _goToTab(2),
      ),
      onReplanTap: () => ReplanRecoveryPage.open(context),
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
      isOffline: finance.isOffline,
      isManualOffline: finance.isManualOfflineMode,
      pendingSyncCount: finance.pendingSyncCount,
      isSyncing: finance.isSyncing,
      onDisableOfflineTap: () => unawaited(finance.setManualOfflineMode(false)),
    );
  }
}
