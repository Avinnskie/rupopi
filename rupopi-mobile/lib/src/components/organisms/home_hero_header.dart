import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/finance_planner_engine.dart';
import 'package:sakuflow/src/lib/rupopi_assets.dart';

import '../../data/bill_debt_model.dart';
import '../../data/budget_model.dart';
import '../../data/savings_goal_model.dart';
import '../../data/wallet_model.dart';
import '../atoms/index.dart';
import '../molecules/index.dart';

class HomeHeroHeader extends StatelessWidget {
  const HomeHeroHeader({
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
    required this.topExpenseCategoryIds,
    required this.alertCount,
    required this.onSelectWalletFilter,
    required this.onToggleObscure,
    required this.onHistoryTap,
    required this.onAlertsTap,
    required this.onAddIncomeTap,
    required this.onFillBalanceTap,
    required this.onQuickExpenseTap,
    required this.onSavingsTap,
    required this.onMoreMenusTap,
    required this.onWalletsTap,
    required this.onInsightTap,
    required this.onSpendingCardTap,
    this.onStreakTap,
    required this.onTryFirstTap,
    required this.onReplanTap,
    required this.onDismissCheckIn,
    required this.onAdoptCheckIn,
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
  final List<String> topExpenseCategoryIds;
  final int alertCount;
  final ValueChanged<String?> onSelectWalletFilter;
  final VoidCallback onToggleObscure;
  final VoidCallback onHistoryTap;
  final VoidCallback onAlertsTap;
  final VoidCallback onAddIncomeTap;
  final VoidCallback onFillBalanceTap;
  final VoidCallback onQuickExpenseTap;
  final VoidCallback onSavingsTap;
  final VoidCallback onMoreMenusTap;
  final VoidCallback onWalletsTap;
  final VoidCallback onInsightTap;
  final VoidCallback onSpendingCardTap;
  final VoidCallback? onStreakTap;
  final VoidCallback onTryFirstTap;
  final VoidCallback onReplanTap;
  final VoidCallback onDismissCheckIn;
  final VoidCallback onAdoptCheckIn;

  String _greetingFirstName() {
    final trimmed = userName.trim();
    if (trimmed.isEmpty) return 'Rupopi';
    return trimmed.split(RegExp(r'\s+')).first;
  }

  @override
  Widget build(BuildContext context) {
    final activeWallet = selectedWalletId != null
        ? wallets.where((w) => w.id == selectedWalletId).firstOrNull
        : null;
    final displayedBalance = activeWallet?.balance ?? totalBalance;
    final firstName = _greetingFirstName();

    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                BouncyTap(
                  scaleDown: 0.92,
                  onTap: onAvatarTap,
                  child: UserAvatar(
                    displayName: firstName,
                    localPhotoPath: avatarLocalPath,
                    remotePhotoUrl: avatarPhotoUrl,
                    size: 38,
                    subtle: true,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Halo, $firstName!',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: SakuColors.ink,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                _HeaderCircleIcon(
                  icon: Icons.history_rounded,
                  tooltip: 'Riwayat',
                  onTap: onHistoryTap,
                ),
                const SizedBox(width: 8),
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    _HeaderCircleIcon(
                      icon: Icons.notifications_none_rounded,
                      tooltip: 'Notifikasi',
                      onTap: onAlertsTap,
                    ),
                    if (alertCount > 0)
                      Positioned(
                        right: 2,
                        top: 2,
                        child: Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: SakuColors.lime,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: SakuColors.canvas,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          HomeHeroCarousel(
            displayedBalance: displayedBalance,
            activeWallet: activeWallet,
            wallets: wallets,
            totalSavings: totalSavings,
            totalSavingsTarget: totalSavingsTarget,
            savingsGoals: savingsGoals,
            budgets: budgets,
            spendByCategory: spendByCategory,
            billsDebts: billsDebts,
            safeToSpendSummary: safeToSpendSummary,
            monthlyVoucherSavings: monthlyVoucherSavings,
            obscureBalance: obscureBalance,
            onSelectWalletFilter: onSelectWalletFilter,
            onToggleObscure: onToggleObscure,
            onFillBalanceTap: onFillBalanceTap,
            onSavingsTap: onSavingsTap,
            onWalletsTap: onWalletsTap,
            onInsightTap: onInsightTap,
            onTryFirstTap: onTryFirstTap,
            onReplanTap: onReplanTap,
          ),
          const SizedBox(height: 14),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: CircleActionButton(
                        icon: Icons.add_rounded,
                        assetPath: RupopiAssets.featIsiSaldo,
                        label: 'Isi Saldo',
                        onTap: onAddIncomeTap,
                      ),
                    ),
                    Expanded(
                      child: CircleActionButton(
                        icon: Icons.receipt_long_outlined,
                        assetPath: RupopiAssets.featCatat,
                        label: 'Catat',
                        onTap: onQuickExpenseTap,
                      ),
                    ),
                    Expanded(
                      child: CircleActionButton(
                        icon: Icons.savings_outlined,
                        assetPath: RupopiAssets.featNabung,
                        label: 'Nabung',
                        onTap: onSavingsTap,
                      ),
                    ),
                    Expanded(
                      child: CircleActionButton(
                        icon: Icons.grid_view_rounded,
                        squircle: true,
                        label: 'Lainnya',
                        onTap: onMoreMenusTap,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                SpendingSummaryCard(
                  monthlyExpense: monthlyExpense,
                  totalAllExpense: totalAllExpense,
                  topCategoryIds: topExpenseCategoryIds,
                  alertCount: alertCount,
                  onTap: onSpendingCardTap,
                ),

                if (loggingStreak != null) ...[
                  const SizedBox(height: 14),
                  LoggingStreakCard(
                    streak: loggingStreak!,
                    onTap: onStreakTap,
                  ),
                ],

                if (weeklyCheckInInsight != null) ...[
                  const SizedBox(height: 14),
                  WeeklyCheckInCard(
                    insight: weeklyCheckInInsight!,
                    onMarkOneTime: onDismissCheckIn,
                    onAdoptPlan: onAdoptCheckIn,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderCircleIcon extends StatelessWidget {
  const _HeaderCircleIcon({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: SakuColors.surface,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: SakuColors.border, width: 1),
            ),
            child: Icon(icon, size: 20, color: SakuColors.ink),
          ),
        ),
      ),
    );
  }
}
