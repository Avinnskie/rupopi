import '../data/bill_debt_model.dart';
import '../data/budget_model.dart';
import '../data/category_catalog.dart';
import '../data/entrusted_fund_model.dart';
import '../data/finance_summary.dart';
import '../data/savings_goal_model.dart';
import '../data/transaction_model.dart';
import '../data/wallet_model.dart';

/// Breakdown of how much personal money is truly safe to spend before the next
/// allowance/payday cycle after excluding entrusted funds, upcoming bills, and
/// remaining monthly essential budgets.
class SafeToSpendSummary {
  const SafeToSpendSummary({
    required this.totalWalletBalance,
    required this.totalEntrustedHeld,
    required this.personalBalance,
    required this.upcomingBillsDue,
    required this.remainingBudgetNeed,
    required this.safeToSpend,
    required this.daysUntilAllowance,
    required this.nextAllowanceDate,
    this.countedWallets = 1,
    this.unfilledWallets = 0,
  });

  final double totalWalletBalance;
  final double totalEntrustedHeld;
  final double personalBalance;
  final double upcomingBillsDue;
  final double remainingBudgetNeed;
  final double safeToSpend;
  final int daysUntilAllowance;
  final DateTime nextAllowanceDate;

  /// Dompet aktif yang saldonya ikut dihitung.
  final int countedWallets;

  /// Dompet aktif yang saldonya belum diisi, jadi tidak ikut dihitung.
  final int unfilledWallets;

  /// Hasilnya masih bisa berubah karena ada saldo yang belum diisi.
  bool get isIncomplete => unfilledWallets > 0;

  /// Belum ada satu pun saldo yang bisa dipakai menghitung.
  bool get hasNoBalance => countedWallets == 0 && unfilledWallets > 0;

  bool get isDeficit => safeToSpend < 0;
  double get deficitAmount => safeToSpend < 0 ? -safeToSpend : 0;
}

/// Result of simulating a potential purchase in "Coba Dulu".
class TryFirstSimulation {
  const TryFirstSimulation({
    required this.safeToSpend,
    required this.itemPrice,
    required this.remainingIfBuy,
    required this.shortfall,
    required this.suggestedAlternativePrice,
    required this.alternativePrice,
    required this.remainingIfAlternative,
  });

  final double safeToSpend;
  final double itemPrice;
  final double remainingIfBuy;
  final double shortfall;
  final double suggestedAlternativePrice;
  final double? alternativePrice;
  final double? remainingIfAlternative;

  bool get isAffordable => remainingIfBuy >= 0;
  bool get isAlternativeAffordable =>
      remainingIfAlternative != null && remainingIfAlternative! >= 0;
}

/// First obligation impacted when cashflow runs tight during "Susun Ulang".
class ImpactedObligation {
  const ImpactedObligation({
    required this.title,
    required this.subtitle,
    required this.requiredAmount,
    required this.shortfallAmount,
    required this.isBill,
  });

  final String title;
  final String subtitle;
  final double requiredAmount;
  final double shortfallAmount;
  final bool isBill;
}

/// Live preview of recovery levers inside "Susun Ulang" before saving changes.
class ReplanPreview {
  const ReplanPreview({
    required this.baseSafeToSpend,
    required this.delayDays,
    required this.extraDelayCost,
    required this.unexpectedExpense,
    required this.budgetReductionTotal,
    required this.savingsPausedTotal,
    required this.beforeBalance,
    required this.afterBalance,
    required this.firstImpacted,
    required this.newAllowanceDate,
  });

  final double baseSafeToSpend;
  final int delayDays;
  final double extraDelayCost;
  final double unexpectedExpense;
  final double budgetReductionTotal;
  final double savingsPausedTotal;
  final double beforeBalance;
  final double afterBalance;
  final ImpactedObligation? firstImpacted;
  final DateTime newAllowanceDate;

  bool get isRecovered => afterBalance >= 0;
  double get remainingShortfall => afterBalance < 0 ? -afterBalance : 0;
  double get totalRelief => budgetReductionTotal + savingsPausedTotal;
}

/// One actionable weekly insight ("1 temuan, 1 tindakan").
class WeeklyCheckInInsight {
  const WeeklyCheckInInsight({
    required this.weekKey,
    required this.categoryId,
    required this.categoryLabel,
    required this.thisWeekSpent,
    required this.expectedWeeklySpent,
    required this.deltaAmount,
    required this.suggestedNextMonthlyBudget,
    required this.headline,
    required this.detail,
    required this.isOverspend,
    required this.voucherSavedThisWeek,
  });

  final String weekKey;
  final String categoryId;
  final String categoryLabel;
  final double thisWeekSpent;
  final double expectedWeeklySpent;
  final double deltaAmount;
  final double suggestedNextMonthlyBudget;
  final String headline;
  final String detail;
  final bool isOverspend;
  final double voucherSavedThisWeek;
}

/// Visual & behavioral state of the daily financial logging streak card.
enum LoggingStreakStatus {
  /// User logged today and holds an active streak (vibrant orange-amber).
  onFire,

  /// User has an active streak through yesterday but hasn't logged today yet (deep crimson warning).
  atRisk,

  /// Brand new user with 0 transactions yet (electric purple motivation).
  freshStart,

  /// User logged previously, missed >= 1 full day, and streak reset to 0 (sky blue recovery).
  broken,
}

/// Single day slot in the 5-day connected streak tracker strip.
class StreakDayStatus {
  const StreakDayStatus({
    required this.date,
    required this.shortLabel,
    required this.isCompleted,
    required this.isToday,
  });

  final DateTime date;
  final String shortLabel;
  final bool isCompleted;
  final bool isToday;
}

/// Live daily logging streak computed from recorded transactions.
class LoggingStreakSummary {
  const LoggingStreakSummary({
    required this.currentStreakDays,
    required this.longestStreakDays,
    required this.totalActiveDays,
    required this.loggedToday,
    required this.status,
    required this.recentDays,
    required this.tagline,
  });

  final int currentStreakDays;
  final int longestStreakDays;
  final int totalActiveDays;
  final bool loggedToday;
  final LoggingStreakStatus status;
  final List<StreakDayStatus> recentDays;
  final String tagline;

  bool get needsActionToday => !loggedToday;
}

class FinancePlannerEngine {
  FinancePlannerEngine._();

  /// Computes Safe-to-Spend ("Sisa Aman Belanja") using active wallets,
  /// active entrusted funds, upcoming unpaid bills/debts due before the next
  /// allowance date, and remaining monthly budgets.
  static SafeToSpendSummary computeSafeToSpend({
    required List<WalletModel> wallets,
    required List<EntrustedFundModel> entrustedFunds,
    required List<BillDebtModel> billsDebts,
    required List<BudgetModel> currentMonthBudgets,
    required Map<String, double> currentMonthSpendByCategory,
    required DateTime nextAllowanceDate,
    DateTime? now,
  }) {
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final allowanceDay = DateTime(
      nextAllowanceDate.year,
      nextAllowanceDate.month,
      nextAllowanceDate.day,
    );
    final daysLeft = allowanceDay.difference(today).inDays.clamp(1, 365);

    // Wallets whose balance was never filled in are unknown, not empty.
    final active = wallets.where((w) => w.isActive);
    final counted = active.where((w) => w.isBalanceKnown).toList();
    final countedIds = counted.map((w) => w.id).toSet();
    final totalWalletBalance =
        counted.fold<double>(0, (sum, w) => sum + w.balance);

    // Only subtract entrusted funds residing in the counted wallets
    final totalEntrustedHeld = entrustedFunds
        .where((f) => !f.isSettled && countedIds.contains(f.walletId))
        .fold<double>(0, (sum, f) => sum + f.remainingAmount);

    final personalBalance = totalWalletBalance - totalEntrustedHeld;

    // Bills & personal debts (not receivables) due on or before nextAllowanceDate
    final upcomingBillsDue = billsDebts
        .where(
          (b) =>
              b.kind != BillDebtKind.receivable &&
              b.status != SettlementStatus.paid &&
              !DateTime(b.dueDate.year, b.dueDate.month, b.dueDate.day)
                  .isAfter(allowanceDay),
        )
        .fold<double>(0, (sum, b) => sum + b.remainingAmount);

    // Remaining monthly budget still allocated across categories
    final remainingBudgetNeed = currentMonthBudgets.fold<double>(0, (sum, b) {
      final spent = currentMonthSpendByCategory[b.categoryId] ?? 0;
      final remaining = (b.limitAmount - spent).clamp(0.0, double.infinity);
      return sum + remaining;
    });

    final safeToSpend =
        personalBalance - upcomingBillsDue - remainingBudgetNeed;

    return SafeToSpendSummary(
      totalWalletBalance: totalWalletBalance,
      totalEntrustedHeld: totalEntrustedHeld,
      personalBalance: personalBalance,
      upcomingBillsDue: upcomingBillsDue,
      remainingBudgetNeed: remainingBudgetNeed,
      safeToSpend: safeToSpend,
      daysUntilAllowance: daysLeft,
      nextAllowanceDate: allowanceDay,
      countedWallets: counted.length,
      unfilledWallets: active.length - counted.length,
    );
  }

  /// Simulates buying an item in "Coba Dulu" and suggests a realistic safe
  /// alternative when the item exceeds current safe-to-spend.
  static TryFirstSimulation simulatePurchase({
    required double safeToSpend,
    required double itemPrice,
    double? alternativePrice,
  }) {
    final remainingIfBuy = safeToSpend - itemPrice;
    final shortfall = remainingIfBuy < 0 ? -remainingIfBuy : 0.0;

    // Suggest a comfortable alternative leaving ~10-15% buffer (rounded to 5.000)
    double suggestedAlt = 0;
    if (safeToSpend > 10000) {
      final raw = (safeToSpend * 0.85).clamp(5000, safeToSpend - 5000);
      suggestedAlt = (raw / 5000).floor() * 5000.0;
    }

    final remainingIfAlt =
        alternativePrice != null ? safeToSpend - alternativePrice : null;

    return TryFirstSimulation(
      safeToSpend: safeToSpend,
      itemPrice: itemPrice,
      remainingIfBuy: remainingIfBuy,
      shortfall: shortfall,
      suggestedAlternativePrice: suggestedAlt,
      alternativePrice: alternativePrice,
      remainingIfAlternative: remainingIfAlt,
    );
  }

  /// Computes a live recovery preview for "Susun Ulang" given delayed allowance
  /// days, unexpected expense, flexible budget trims, and paused savings.
  static ReplanPreview computeReplanPreview({
    required SafeToSpendSummary baseSummary,
    required List<BillDebtModel> billsDebts,
    required List<BudgetModel> currentMonthBudgets,
    required Map<String, double> currentMonthSpendByCategory,
    required List<SavingsGoalModel> savingsGoals,
    required int delayDays,
    required double unexpectedExpense,
    required Map<String, double> budgetTrimById,
    required Set<String> pausedSavingsGoalIds,
  }) {
    // Estimate daily essential burn rate from remaining budgets / days left
    final dailyEssentialRate = baseSummary.daysUntilAllowance > 0
        ? (baseSummary.remainingBudgetNeed / baseSummary.daysUntilAllowance)
            .clamp(0.0, 250000.0)
        : 0.0;
    final extraDelayCost = (delayDays * dailyEssentialRate).roundToDouble();

    final beforeBalance =
        baseSummary.safeToSpend - extraDelayCost - unexpectedExpense;

    final budgetReductionTotal = budgetTrimById.values
        .fold<double>(0, (sum, trim) => sum + trim.clamp(0, double.infinity));

    final savingsPausedTotal = savingsGoals
        .where((g) => pausedSavingsGoalIds.contains(g.id) && !g.isCompleted)
        .fold<double>(
          0,
          (sum, g) => sum + (g.suggestedMonthlyDeposit ?? 0),
        );

    final afterBalance =
        beforeBalance + budgetReductionTotal + savingsPausedTotal;

    final newAllowanceDate =
        baseSummary.nextAllowanceDate.add(Duration(days: delayDays));

    // Determine the first obligation impacted if balance before recovery is negative
    ImpactedObligation? firstImpacted;
    if (beforeBalance < 0) {
      final shortage = -beforeBalance;
      final upcomingPayables = billsDebts
          .where(
            (b) =>
                b.kind != BillDebtKind.receivable &&
                b.status != SettlementStatus.paid,
          )
          .toList()
        ..sort((a, b) => a.dueDate.compareTo(b.dueDate));

      if (upcomingPayables.isNotEmpty) {
        final first = upcomingPayables.first;
        final days = first.daysUntilDue;
        final dueLabel = days < 0
            ? 'Terlambat ${days.abs()} hari'
            : days == 0
                ? 'Jatuh tempo hari ini'
                : 'Jatuh tempo $days hari lagi';
        firstImpacted = ImpactedObligation(
          title: first.title,
          subtitle: '${first.counterparty} - $dueLabel',
          requiredAmount: first.remainingAmount,
          shortfallAmount: shortage,
          isBill: true,
        );
      } else if (currentMonthBudgets.isNotEmpty) {
        // Fallback: largest remaining essential budget impacted
        final sortedBudgets = [...currentMonthBudgets]..sort((a, b) {
            final remA = (a.limitAmount -
                    (currentMonthSpendByCategory[a.categoryId] ?? 0))
                .clamp(0.0, double.infinity);
            final remB = (b.limitAmount -
                    (currentMonthSpendByCategory[b.categoryId] ?? 0))
                .clamp(0.0, double.infinity);
            return remB.compareTo(remA);
          });
        final topBudget = sortedBudgets.first;
        final cat = CategoryCatalog.byId(topBudget.categoryId);
        final rem = (topBudget.limitAmount -
                (currentMonthSpendByCategory[topBudget.categoryId] ?? 0))
            .clamp(0.0, double.infinity);
        firstImpacted = ImpactedObligation(
          title: 'Budget ${cat.label}',
          subtitle: 'Kebutuhan bulanan terdampak pertama',
          requiredAmount: rem,
          shortfallAmount: shortage,
          isBill: false,
        );
      }
    }

    return ReplanPreview(
      baseSafeToSpend: baseSummary.safeToSpend,
      delayDays: delayDays,
      extraDelayCost: extraDelayCost,
      unexpectedExpense: unexpectedExpense,
      budgetReductionTotal: budgetReductionTotal,
      savingsPausedTotal: savingsPausedTotal,
      beforeBalance: beforeBalance,
      afterBalance: afterBalance,
      firstImpacted: firstImpacted,
      newAllowanceDate: newAllowanceDate,
    );
  }

  /// Generates at most ONE clear, actionable weekly check-in insight by comparing
  /// the last 7 days of personal expenses against monthly budgets (weekly pace)
  /// or the previous 7-day baseline.
  static WeeklyCheckInInsight? computeWeeklyCheckIn({
    required List<TransactionModel> transactions,
    required List<BudgetModel> currentMonthBudgets,
    required Set<String> dismissedWeekKeys,
    DateTime? now,
  }) {
    final ref = now ?? DateTime.now();
    final todayEnd = DateTime(ref.year, ref.month, ref.day, 23, 59, 59);
    final weekStart = todayEnd.subtract(const Duration(days: 7));
    final prevWeekStart = todayEnd.subtract(const Duration(days: 14));

    // ISO-like week identifier (e.g. 2026-W50)
    final dayOfYear = ref.difference(DateTime(ref.year, 1, 1)).inDays + 1;
    final weekNum = ((dayOfYear - ref.weekday + 10) / 7).floor().clamp(1, 53);
    final weekKey = '${ref.year}-W${weekNum.toString().padLeft(2, '0')}';

    if (dismissedWeekKeys.contains(weekKey)) return null;

    final personalExpenses = transactions
        .where((t) => t.type == TransactionType.expense && !t.isEntrusted)
        .toList();

    final thisWeekByCat = <String, double>{};
    final prevWeekByCat = <String, double>{};
    double voucherSavedThisWeek = 0;

    for (final tx in personalExpenses) {
      if (tx.occurredAt.isAfter(weekStart) &&
          !tx.occurredAt.isAfter(todayEnd)) {
        thisWeekByCat[tx.categoryId] =
            (thisWeekByCat[tx.categoryId] ?? 0) + tx.amount;
        voucherSavedThisWeek += tx.discountAmount;
      } else if (tx.occurredAt.isAfter(prevWeekStart) &&
          !tx.occurredAt.isAfter(weekStart)) {
        prevWeekByCat[tx.categoryId] =
            (prevWeekByCat[tx.categoryId] ?? 0) + tx.amount;
      }
    }

    if (thisWeekByCat.isEmpty) return null;

    final budgetByCat = {for (final b in currentMonthBudgets) b.categoryId: b};

    String? topCatId;
    double bestOverspendDelta = 0;
    double topExpected = 0;
    double topActual = 0;

    for (final entry in thisWeekByCat.entries) {
      final catId = entry.key;
      final actual = entry.value;
      final budget = budgetByCat[catId];
      final expected = budget != null
          ? budget.limitAmount / 4.0
          : (prevWeekByCat[catId] ?? 0);

      if (expected <= 0) continue;
      final delta = actual - expected;
      if (delta >= 15000 && delta > bestOverspendDelta) {
        bestOverspendDelta = delta;
        topCatId = catId;
        topExpected = expected;
        topActual = actual;
      }
    }

    if (topCatId != null) {
      final cat = CategoryCatalog.byId(topCatId);
      final currentBudget = budgetByCat[topCatId];
      // Propose a realistic monthly budget shifted by this week's excess or 4x weekly
      final suggestedMonthly = currentBudget != null
          ? (((currentBudget.limitAmount + bestOverspendDelta) / 5000).ceil() *
              5000.0)
          : (((topActual * 4) / 10000).ceil() * 10000.0);

      return WeeklyCheckInInsight(
        weekKey: weekKey,
        categoryId: topCatId,
        categoryLabel: cat.label,
        thisWeekSpent: topActual,
        expectedWeeklySpent: topExpected,
        deltaAmount: bestOverspendDelta,
        suggestedNextMonthlyBudget: suggestedMonthly,
        headline:
            'Biaya ${cat.label} minggu ini lebih tinggi dari perkiraan.',
        detail:
            'Terpakai lebih banyak sebesar selisih minggu ini. Tandai sekali saja atau sesuaikan rencana bulan ini.',
        isOverspend: true,
        voucherSavedThisWeek: voucherSavedThisWeek,
      );
    }

    // Otherwise highlight the highest spending category this week as a calm check-in
    final sorted = thisWeekByCat.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final top = sorted.first;
    final cat = CategoryCatalog.byId(top.key);
    final budget = budgetByCat[top.key];
    final expected = budget != null ? budget.limitAmount / 4.0 : top.value;
    final suggestedMonthly = budget != null
        ? budget.limitAmount
        : (((top.value * 4) / 10000).ceil() * 10000.0);

    return WeeklyCheckInInsight(
      weekKey: weekKey,
      categoryId: top.key,
      categoryLabel: cat.label,
      thisWeekSpent: top.value,
      expectedWeeklySpent: expected,
      deltaAmount: (top.value - expected).clamp(0, double.infinity),
      suggestedNextMonthlyBudget: suggestedMonthly,
      headline: voucherSavedThisWeek > 0
          ? 'Pengeluaran minggu ini terkendali & hemat voucher!'
          : 'Pengeluaran terbesar minggu ini di ${cat.label}.',
      detail: budget == null
          ? 'Belum ada patokan budget ${cat.label}. Mau jadikan pola minggu ini sebagai target bulanan?'
          : 'Semua kategori masih sesuai ritme rencana minggu ini.',
      isOverspend: false,
      voucherSavedThisWeek: voucherSavedThisWeek,
    );
  }

  static String _shortIndoWeekday(int weekday) => switch (weekday) {
        DateTime.monday => 'Sn',
        DateTime.tuesday => 'Sl',
        DateTime.wednesday => 'Rb',
        DateTime.thursday => 'Km',
        DateTime.friday => 'Jm',
        DateTime.saturday => 'Sb',
        DateTime.sunday => 'Mg',
        _ => 'Hr',
      };

  /// Computes the user's consecutive daily logging streak, longest record,
  /// current visual mood state (onFire / atRisk / freshStart / broken), and
  /// the rolling 5-day tracker strip ending today.
  static LoggingStreakSummary computeLoggingStreak({
    required List<TransactionModel> transactions,
    DateTime? now,
  }) {
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final activeDays = <DateTime>{};
    for (final tx in transactions) {
      final d = DateTime(
        tx.occurredAt.year,
        tx.occurredAt.month,
        tx.occurredAt.day,
      );
      if (!d.isAfter(today)) {
        activeDays.add(d);
      }
    }
    return _buildLoggingStreak(activeDays, today);
  }

  /// Menghitung streak persis identik dengan [computeLoggingStreak] memakai peta
  /// `YYYY-MM-DD -> jumlah transaksi` dari [FinanceSummary.dayCounts], sehingga
  /// rekor terpanjang dan total hari aktif tetap 100% akurat saat riwayat lama
  /// belum dimuat seluruhnya.
  static LoggingStreakSummary computeLoggingStreakFromDayCounts({
    required Map<String, int> dayCounts,
    DateTime? now,
  }) {
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final activeDays = <DateTime>{};
    for (final entry in dayCounts.entries) {
      if (entry.value <= 0) continue;
      final parsed = FinanceSummary.parseDayKey(entry.key);
      if (parsed != null && !parsed.isAfter(today)) {
        activeDays.add(parsed);
      }
    }
    return _buildLoggingStreak(activeDays, today);
  }

  static LoggingStreakSummary _buildLoggingStreak(
    Set<DateTime> activeDays,
    DateTime today,
  ) {
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    final loggedToday = activeDays.contains(today);

    int currentStreak = 0;
    if (loggedToday) {
      var cursor = today;
      while (activeDays.contains(cursor)) {
        currentStreak++;
        cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
      }
    } else if (activeDays.contains(yesterday)) {
      var cursor = yesterday;
      while (activeDays.contains(cursor)) {
        currentStreak++;
        cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
      }
    }

    final sortedDays = activeDays.toList()..sort();
    int longestStreak = 0;
    int run = 0;
    DateTime? prev;
    for (final day in sortedDays) {
      if (prev != null &&
          DateTime(prev.year, prev.month, prev.day + 1) == day) {
        run++;
      } else {
        run = 1;
      }
      if (run > longestStreak) longestStreak = run;
      prev = day;
    }

    final LoggingStreakStatus status;
    if (loggedToday && currentStreak > 0) {
      status = LoggingStreakStatus.onFire;
    } else if (!loggedToday && currentStreak > 0) {
      status = LoggingStreakStatus.atRisk;
    } else if (activeDays.isEmpty) {
      status = LoggingStreakStatus.freshStart;
    } else {
      status = LoggingStreakStatus.broken;
    }

    final recentDays = List<StreakDayStatus>.generate(5, (index) {
      final offset = index - 4; // -4, -3, -2, -1, 0 (today)
      final date = DateTime(today.year, today.month, today.day + offset);
      return StreakDayStatus(
        date: date,
        shortLabel: _shortIndoWeekday(date.weekday),
        isCompleted: activeDays.contains(date),
        isToday: offset == 0,
      );
    });

    final tagline = switch (status) {
      LoggingStreakStatus.onFire => currentStreak >= 30
          ? 'Rupi melesat! Keuanganmu super rapi!'
          : currentStreak >= 7
              ? 'Keren! Rupi bangga banget sama kamu!'
              : currentStreak >= 3
                  ? 'On fire! Terus jaga ritme catatnya!'
                  : 'Mantap! Catatan hari ini sudah aman!',
      LoggingStreakStatus.atRisk =>
        'Waduh! Catat hari ini biar streak aman!',
      LoggingStreakStatus.freshStart =>
        'Yuk mulai rekor catat pertamamu!',
      LoggingStreakStatus.broken => longestStreak > 1
          ? 'Rupi kangen! Rekor terbaikmu $longestStreak hari'
          : 'Tolong Rupi, yuk catat lagi hari ini!',
    };

    return LoggingStreakSummary(
      currentStreakDays: currentStreak,
      longestStreakDays: longestStreak,
      totalActiveDays: activeDays.length,
      loggedToday: loggedToday,
      status: status,
      recentDays: recentDays,
      tagline: tagline,
    );
  }
}
