import 'package:flutter_test/flutter_test.dart';
import 'package:sakuflow/src/data/bill_debt_model.dart';
import 'package:sakuflow/src/data/budget_model.dart';
import 'package:sakuflow/src/data/entrusted_fund_model.dart';
import 'package:sakuflow/src/data/savings_goal_model.dart';
import 'package:sakuflow/src/data/transaction_model.dart';
import 'package:sakuflow/src/data/wallet_model.dart';
import 'package:sakuflow/src/lib/finance_planner_engine.dart';

void main() {
  group('FinancePlannerEngine', () {
    final now = DateTime(2026, 12, 14, 12, 0);
    final nextAllowance = DateTime(2026, 12, 20);

    test(
      'computes Safe-to-Spend excluding Uang Titipan, upcoming bills, and remaining budgets',
      () {
        // User has Rp540k in wallet: Rp180k is entrusted roommate rent, Rp360k personal.
        // Upcoming bill Rp135k + remaining food/transport budget Rp150k -> Rp75k safe to spend!
        const wallets = [
          WalletModel(
            id: 'w1',
            name: 'Rekening Utama',
            type: WalletType.bank,
            accountSuffix: '0001',
            balance: 540000,
            theme: WalletCardTheme.yellow,
          ),
        ];
        final entrusted = [
          EntrustedFundModel(
            id: 'e1',
            walletId: 'w1',
            title: 'Bayar Kos Bersama',
            ownerName: 'Teman Kos',
            amount: 180000,
            createdAt: now,
          ),
        ];
        final bills = [
          BillDebtModel(
            id: 'b1',
            kind: BillDebtKind.bill,
            title: 'Listrik & WiFi',
            counterparty: 'Kos',
            amount: 135000,
            dueDate: DateTime(2026, 12, 17),
          ),
        ];
        final budgets = [
          const BudgetModel(
            id: 'bg1',
            categoryId: 'food',
            monthKey: '2026-12',
            limitAmount: 150000,
          ),
        ];

        final summary = FinancePlannerEngine.computeSafeToSpend(
          wallets: wallets,
          entrustedFunds: entrusted,
          billsDebts: bills,
          currentMonthBudgets: budgets,
          currentMonthSpendByCategory: const {},
          nextAllowanceDate: nextAllowance,
          now: now,
        );

        expect(summary.totalWalletBalance, 540000);
        expect(summary.totalEntrustedHeld, 180000);
        expect(summary.personalBalance, 360000);
        expect(summary.upcomingBillsDue, 135000);
        expect(summary.remainingBudgetNeed, 150000);
        expect(summary.safeToSpend, 75000);
        expect(summary.daysUntilAllowance, 6);

        // Coba Dulu: item Rp120k -> shortfall Rp45k; alternative Rp65k -> remaining Rp10k
        final sim = FinancePlannerEngine.simulatePurchase(
          safeToSpend: summary.safeToSpend,
          itemPrice: 120000,
          alternativePrice: 65000,
        );
        expect(sim.isAffordable, isFalse);
        expect(sim.shortfall, 45000);
        expect(sim.isAlternativeAffordable, isTrue);
        expect(sim.remainingIfAlternative, 10000);
      },
    );

    test(
      'Susun Ulang identifies first impacted bill and previews relief before saving',
      () {
        final summary = SafeToSpendSummary(
          totalWalletBalance: 360000,
          totalEntrustedHeld: 0,
          personalBalance: 360000,
          upcomingBillsDue: 135000,
          remainingBudgetNeed: 150000,
          safeToSpend: 75000,
          daysUntilAllowance: 5,
          nextAllowanceDate: DateTime(2026, 12, 19),
        );
        final bills = [
          BillDebtModel(
            id: 'b1',
            kind: BillDebtKind.bill,
            title: 'Tagihan Kos',
            counterparty: 'Ibu Kos',
            amount: 135000,
            dueDate: DateTime(2026, 12, 17),
          ),
        ];
        final budgets = [
          const BudgetModel(
            id: 'bg1',
            categoryId: 'entertainment',
            monthKey: '2026-12',
            limitAmount: 150000,
          ),
        ];
        final goals = [
          SavingsGoalModel(
            id: 'g1',
            title: 'Ke Bandung',
            targetAmount: 500000,
            currentAmount: 200000,
            deadline: DateTime(2027, 3, 14),
            colorHex: '#2CF5B8',
            iconKey: 'flight',
          ),
        ];

        // Allowance delayed 3 days (3 * 30k = 90k) + unexpected 50k -> shortfall 65k
        final before = FinancePlannerEngine.computeReplanPreview(
          baseSummary: summary,
          billsDebts: bills,
          currentMonthBudgets: budgets,
          currentMonthSpendByCategory: const {},
          savingsGoals: goals,
          delayDays: 3,
          unexpectedExpense: 50000,
          budgetTrimById: const {},
          pausedSavingsGoalIds: const {},
        );
        expect(before.isRecovered, isFalse);
        expect(before.firstImpacted?.title, 'Tagihan Kos');
        expect(before.remainingShortfall, 65000);

        // Trim Rp70k from flexible budget -> recovered (+Rp5k)!
        final after = FinancePlannerEngine.computeReplanPreview(
          baseSummary: summary,
          billsDebts: bills,
          currentMonthBudgets: budgets,
          currentMonthSpendByCategory: const {},
          savingsGoals: goals,
          delayDays: 3,
          unexpectedExpense: 50000,
          budgetTrimById: const {'bg1': 70000},
          pausedSavingsGoalIds: const {},
        );
        expect(after.isRecovered, isTrue);
        expect(after.afterBalance, 5000);
      },
    );

    test(
      'Check-in Mingguan surfaces highest category overspend and respects dismissal',
      () {
        final txs = [
          TransactionModel(
            id: 't1',
            walletId: 'w1',
            title: 'Ojek & Bensin',
            categoryId: 'transport',
            type: TransactionType.expense,
            amount: 135000,
            occurredAt: now.subtract(const Duration(days: 1)),
          ),
          // Entrusted expense must NOT trigger personal overspend!
          TransactionModel(
            id: 't2',
            walletId: 'w1',
            title: 'Bayar Titipan Kos',
            categoryId: 'bills',
            type: TransactionType.expense,
            amount: 900000,
            isEntrusted: true,
            occurredAt: now.subtract(const Duration(days: 1)),
          ),
        ];
        final budgets = [
          const BudgetModel(
            id: 'bg-tr',
            categoryId: 'transport',
            monthKey: '2026-12',
            limitAmount: 400000, // expected weekly = 100k -> +35k overspend!
          ),
        ];

        final insight = FinancePlannerEngine.computeWeeklyCheckIn(
          transactions: txs,
          currentMonthBudgets: budgets,
          dismissedWeekKeys: const {},
          now: now,
        );

        expect(insight, isNotNull);
        expect(insight!.categoryId, 'transport');
        expect(insight.isOverspend, isTrue);
        expect(insight.deltaAmount, 35000);

        final afterDismiss = FinancePlannerEngine.computeWeeklyCheckIn(
          transactions: txs,
          currentMonthBudgets: budgets,
          dismissedWeekKeys: {insight.weekKey},
          now: now,
        );
        expect(afterDismiss, isNull);
      },
    );
  });
}
