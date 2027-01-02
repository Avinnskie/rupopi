import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/finance_planner_engine.dart';

import '../../data/bill_debt_model.dart';
import '../../data/budget_model.dart';
import '../../data/savings_goal_model.dart';
import '../../data/transaction_model.dart';
import '../../data/wallet_model.dart';
import '../atoms/index.dart';
import '../molecules/index.dart';
import '../organisms/index.dart';

class HomeTemplate extends StatelessWidget {
  const HomeTemplate({
    super.key,
    required this.userName,
    this.avatarLocalPath,
    this.avatarPhotoUrl,
    this.onAvatarTap,
    required this.isCloudSynced,
    required this.totalBalance,
    required this.monthlyIncome,
    required this.monthlyExpense,
    required this.totalAllExpense,
    required this.totalSavings,
    required this.totalSavingsTarget,
    required this.savingsGoals,
    required this.budgets,
    required this.spendByCategory,
    required this.billsDebts,
    required this.safeToSpendSummary,
    required this.monthlyVoucherSavings,
    this.loggingStreak,
    this.weeklyCheckInInsight,
    required this.obscureBalance,
    required this.wallets,
    required this.selectedWalletId,
    required this.walletsById,
    required this.transactions,
    required this.topExpenseCategoryIds,
    required this.alertCount,
    required this.onSelectWalletFilter,
    required this.onToggleObscure,
    required this.onAlertsTap,
    required this.onAddIncomeTap,
    required this.onFillBalanceTap,
    required this.onQuickExpenseTap,
    required this.onSavingsTap,
    required this.onMoreMenusTap,
    required this.onWalletsTap,
    required this.onInsightTap,
    required this.onViewAllHistoryTap,
    required this.onSpendingCardTap,
    this.onStreakTap,
    required this.onTryFirstTap,
    required this.onReplanTap,
    required this.onDismissCheckIn,
    required this.onAdoptCheckIn,
    required this.onDeleteTransaction,
    required this.onRefresh,
    this.isOffline = false,
    this.isManualOffline = false,
    this.pendingSyncCount = 0,
    this.isSyncing = false,
    this.onDisableOfflineTap,
  });

  final String userName;
  final String? avatarLocalPath;
  final String? avatarPhotoUrl;
  final VoidCallback? onAvatarTap;
  final bool isCloudSynced;
  final double totalBalance;
  final double monthlyIncome;
  final double monthlyExpense;
  final double totalAllExpense;
  final double totalSavings;
  final double totalSavingsTarget;
  final List<SavingsGoalModel> savingsGoals;
  final List<BudgetModel> budgets;
  final Map<String, double> spendByCategory;
  final List<BillDebtModel> billsDebts;
  final SafeToSpendSummary safeToSpendSummary;
  final double monthlyVoucherSavings;
  final LoggingStreakSummary? loggingStreak;
  final WeeklyCheckInInsight? weeklyCheckInInsight;
  final bool obscureBalance;
  final List<WalletModel> wallets;
  final String? selectedWalletId;
  final Map<String, WalletModel> walletsById;
  final List<TransactionModel> transactions;
  final List<String> topExpenseCategoryIds;
  final int alertCount;
  final ValueChanged<String?> onSelectWalletFilter;
  final VoidCallback onToggleObscure;
  final VoidCallback onAlertsTap;
  final VoidCallback onAddIncomeTap;
  final VoidCallback onFillBalanceTap;
  final VoidCallback onQuickExpenseTap;
  final VoidCallback onSavingsTap;
  final VoidCallback onMoreMenusTap;
  final VoidCallback onWalletsTap;
  final VoidCallback onInsightTap;
  final VoidCallback onViewAllHistoryTap;
  final VoidCallback onSpendingCardTap;
  final VoidCallback? onStreakTap;
  final VoidCallback onTryFirstTap;
  final VoidCallback onReplanTap;
  final VoidCallback onDismissCheckIn;
  final VoidCallback onAdoptCheckIn;
  final ValueChanged<String> onDeleteTransaction;
  final Future<void> Function() onRefresh;
  final bool isOffline;
  final bool isManualOffline;
  final int pendingSyncCount;
  final bool isSyncing;
  final VoidCallback? onDisableOfflineTap;

  @override
  Widget build(BuildContext context) {
    return AmbientGlowBackground(
      child: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: onRefresh,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: Column(
              children: [
                if (isOffline || pendingSyncCount > 0)
                  OfflineSyncBanner(
                    isOffline: isOffline,
                    isManualOffline: isManualOffline,
                    pendingCount: pendingSyncCount,
                    isSyncing: isSyncing,
                    onSyncTap: () => onRefresh(),
                    onDisableOfflineTap: onDisableOfflineTap,
                  ),
                HomeHeroHeader(
                  userName: userName,
                  avatarLocalPath: avatarLocalPath,
                  avatarPhotoUrl: avatarPhotoUrl,
                  onAvatarTap: onAvatarTap,
                  isCloudSynced: isCloudSynced,
                  totalBalance: totalBalance,
                  monthlyIncome: monthlyIncome,
                  monthlyExpense: monthlyExpense,
                  totalAllExpense: totalAllExpense,
                  totalSavings: totalSavings,
                  totalSavingsTarget: totalSavingsTarget,
                  savingsGoals: savingsGoals,
                  budgets: budgets,
                  spendByCategory: spendByCategory,
                  billsDebts: billsDebts,
                  safeToSpendSummary: safeToSpendSummary,
                  monthlyVoucherSavings: monthlyVoucherSavings,
                  loggingStreak: loggingStreak,
                  weeklyCheckInInsight: weeklyCheckInInsight,
                  obscureBalance: obscureBalance,
                  wallets: wallets,
                  selectedWalletId: selectedWalletId,
                  topExpenseCategoryIds: topExpenseCategoryIds,
                  alertCount: alertCount,
                  onSelectWalletFilter: onSelectWalletFilter,
                  onToggleObscure: onToggleObscure,
                  onHistoryTap: onViewAllHistoryTap,
                  onAlertsTap: onAlertsTap,
                  onAddIncomeTap: onAddIncomeTap,
                  onFillBalanceTap: onFillBalanceTap,
                  onQuickExpenseTap: onQuickExpenseTap,
                  onSavingsTap: onSavingsTap,
                  onMoreMenusTap: onMoreMenusTap,
                  onWalletsTap: onWalletsTap,
                  onInsightTap: onInsightTap,
                  onSpendingCardTap: onSpendingCardTap,
                  onStreakTap: onStreakTap,
                  onTryFirstTap: onTryFirstTap,
                  onReplanTap: onReplanTap,
                  onDismissCheckIn: onDismissCheckIn,
                  onAdoptCheckIn: onAdoptCheckIn,
                ),
                TransactionsSection(
                  transactions: transactions,
                  walletsById: walletsById,
                  onDeleteTransaction: onDeleteTransaction,
                  compactHomeMode: true,
                  maxPreviewItems: 2,
                  onViewAllTap: onViewAllHistoryTap,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
