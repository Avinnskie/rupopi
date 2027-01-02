import 'dart:convert';

import 'package:sakuflow/src/data/bill_debt_model.dart';
import 'package:sakuflow/src/data/budget_model.dart';
import 'package:sakuflow/src/data/savings_goal_model.dart';
import 'package:sakuflow/src/data/transaction_model.dart';
import 'package:sakuflow/src/lib/finance_planner_engine.dart';
import 'package:sakuflow/src/lib/formatters.dart';

/// Deep-link actions triggered when the user taps a Rupopi home screen widget
/// (or a quick-action pill inside it) on Android or iOS.
enum HomeWidgetAction {
  catat,
  isiSaldo,
  scan,
  suara,
  tabungan,
  tagihan,
  budget,
  streak,
  home,
}

extension HomeWidgetActionX on HomeWidgetAction {
  String get routeSegment => switch (this) {
    HomeWidgetAction.catat => 'catat',
    HomeWidgetAction.isiSaldo => 'isi_saldo',
    HomeWidgetAction.scan => 'scan',
    HomeWidgetAction.suara => 'suara',
    HomeWidgetAction.tabungan => 'tabungan',
    HomeWidgetAction.tagihan => 'tagihan',
    HomeWidgetAction.budget => 'budget',
    HomeWidgetAction.streak => 'streak',
    HomeWidgetAction.home => 'home',
  };

  Uri get deepLinkUri => Uri.parse('rupopi://widget/$routeSegment?homeWidget');

  static HomeWidgetAction? fromUri(Uri? uri) {
    if (uri == null) return null;
    final segments = <String>[
      if (uri.host.isNotEmpty && uri.host != 'widget') uri.host,
      ...uri.pathSegments.where((s) => s.isNotEmpty),
    ];
    final key = (segments.isNotEmpty ? segments.last : '').toLowerCase();
    return switch (key) {
      'catat' || 'expense' => HomeWidgetAction.catat,
      'isi_saldo' || 'income' => HomeWidgetAction.isiSaldo,
      'scan' || 'scanner' => HomeWidgetAction.scan,
      'suara' || 'voice' => HomeWidgetAction.suara,
      'tabungan' || 'savings' => HomeWidgetAction.tabungan,
      'tagihan' || 'bills' => HomeWidgetAction.tagihan,
      'budget' || 'budgets' => HomeWidgetAction.budget,
      'streak' => HomeWidgetAction.streak,
      'home' || 'beranda' => HomeWidgetAction.home,
      _ => null,
    };
  }
}

/// Compact representation of a savings goal serialized for interactive
/// goal-cycling directly on the Android & iOS home screen widgets.
class WidgetSavingsGoalEntry {
  const WidgetSavingsGoalEntry({
    required this.title,
    required this.progressPct,
    required this.collectedText,
    required this.targetText,
    this.iconKey = 'savings',
  });

  final String title;
  final int progressPct;
  final String collectedText;
  final String targetText;
  final String iconKey;

  Map<String, Object> toJson() => <String, Object>{
    'title': title,
    'pct': progressPct,
    'collected': collectedText,
    'target': targetText,
    'icon': iconKey,
  };
}

/// Canonical snapshot synchronized between Flutter and both Android AppWidgets
/// (2x2 & 4x2) and iOS WidgetKit SwiftUI extensions (Small & Medium).
class HomeWidgetSnapshot {
  const HomeWidgetSnapshot({
    required this.userName,
    required this.hideBalance,
    required this.totalBalanceText,
    required this.safeToSpendText,
    required this.monthlyExpenseText,
    required this.voucherSavingsText,
    required this.streakDays,
    required this.streakLongestDays,
    required this.streakStatus,
    required this.streakLoggedToday,
    required this.streakHeadline,
    required this.streakTagline,
    required this.streakWideTagline,
    required this.streakDaysMask,
    required this.streakDayLabels,
    required this.hasSavingsGoal,
    required this.savingsTitle,
    required this.savingsIconKey,
    required this.savingsProgressPct,
    required this.savingsCollectedText,
    required this.savingsTargetText,
    required this.savingsGoals,
    required this.hasUpcomingBill,
    required this.billTitle,
    required this.billDueText,
    required this.billIsUrgent,
    required this.hasBudgets,
    required this.budgetUsedPct,
    required this.budgetTitleText,
    required this.budgetSubtitleText,
    required this.budgetIsWarning,
    required this.updatedAtText,
    this.dailyExpenses7d = const [0, 0, 0, 0, 0, 0, 0],
    this.dailyLabels7d = 'S,S,R,K,J,S,M',
    this.safeToSpendTight = false,
  });

  static const String appGroupId = 'group.com.sakuflow.sakuflow';
  static const String streakWidgetIosKind = 'RupopiStreakWidget';
  static const String quickSummaryWidgetIosKind = 'RupopiQuickSummaryWidget';
  static const String goalsBillsWidgetIosKind = 'RupopiGoalsBillsWidget';

  static const String streakWidgetAndroidName = 'RupopiStreakWidgetProvider';
  static const String streakWideWidgetAndroidName =
      'RupopiStreakWideWidgetProvider';
  static const String quickSummaryWidgetAndroidName =
      'RupopiQuickSummaryWidgetProvider';
  static const String goalsBillsWidgetAndroidName =
      'RupopiGoalsBillsWidgetProvider';
  static const String quickLogWidgetAndroidName =
      'RupopiQuickLogWidgetProvider';

  final String userName;
  final bool hideBalance;
  final String totalBalanceText;
  final String safeToSpendText;
  final String monthlyExpenseText;
  final String voucherSavingsText;

  final int streakDays;
  final int streakLongestDays;
  final String streakStatus;
  final bool streakLoggedToday;
  final String streakHeadline;
  final String streakTagline;
  final String streakWideTagline;
  final String streakDaysMask;
  final String streakDayLabels;

  final bool hasSavingsGoal;
  final String savingsTitle;
  final String savingsIconKey;
  final int savingsProgressPct;
  final String savingsCollectedText;
  final String savingsTargetText;
  final List<WidgetSavingsGoalEntry> savingsGoals;

  final bool hasUpcomingBill;
  final String billTitle;
  final String billDueText;
  final bool billIsUrgent;

  final bool hasBudgets;
  final int budgetUsedPct;
  final String budgetTitleText;
  final String budgetSubtitleText;
  final bool budgetIsWarning;

  final String updatedAtText;
  final List<int> dailyExpenses7d;
  final String dailyLabels7d;
  final bool safeToSpendTight;

  String get savingsGoalsJson =>
      jsonEncode(savingsGoals.map((g) => g.toJson()).toList());

  String get dailyExpenses7dJson => jsonEncode(dailyExpenses7d);

  static const _weekdayShort = ['Sn', 'Sl', 'Rb', 'Km', 'Jm', 'Sb', 'Mg'];

  factory HomeWidgetSnapshot.fromFinance({
    required String userName,
    required double totalBalance,
    required double safeToSpend,
    bool isIncomplete = false,
    bool hasNoBalance = false,
    required double monthlyExpense,
    double monthlyVoucherSavings = 0,
    required bool hideBalance,
    required LoggingStreakSummary streak,
    required List<SavingsGoalModel> savingsGoals,
    required List<BillDebtModel> billsDebts,
    List<BudgetModel> currentMonthBudgets = const [],
    Map<String, double> spendByCategory = const {},
    List<TransactionModel> transactions = const [],
    DateTime? now,
  }) {
    final ref = now ?? DateTime.now();
    final firstName = userName.trim().isEmpty
        ? 'Kamu'
        : userName.trim().split(RegExp(r'\s+')).first;

    // 1. Streak widget fields (2x2 compact + 4x2 expressive copy matching LoggingStreakCard)
    final statusName = streak.status.name;
    final streakHeadline = streak.currentStreakDays > 0
        ? '${streak.currentStreakDays} Hari'
        : '0 Hari';
    final streakTagline = switch (streak.status) {
      LoggingStreakStatus.onFire => 'Hari ini aman!',
      LoggingStreakStatus.atRisk => 'Catat biar aman!',
      LoggingStreakStatus.freshStart => 'Yuk mulai catat!',
      LoggingStreakStatus.broken => 'Rupi kangen!',
    };
    final streakWideTagline = switch (streak.status) {
      LoggingStreakStatus.onFire =>
        streak.currentStreakDays >= 7
            ? 'Rupi melesat! Keuanganmu super rapi!'
            : 'Mantap! Catatan hari ini sudah aman!',
      LoggingStreakStatus.atRisk => 'Waduh! Catat hari ini biar streak aman!',
      LoggingStreakStatus.freshStart => 'Yuk mulai rekor catat pertamamu!',
      LoggingStreakStatus.broken =>
        streak.longestStreakDays > 1
            ? 'Rupi kangen! Rekor terbaikmu ${streak.longestStreakDays} hari'
            : 'Tolong Rupi, yuk catat lagi hari ini!',
    };

    final maskBuf = StringBuffer();
    final labels = <String>[];
    for (final day in streak.recentDays.take(5)) {
      maskBuf.write(day.isCompleted ? '1' : '0');
      labels.add(day.shortLabel);
    }
    final streakMask = maskBuf.length == 5
        ? maskBuf.toString()
        : maskBuf.toString().padLeft(5, '0');
    final dayLabelsCsv = labels.length == 5
        ? labels.join(',')
        : 'Sn,Sl,Rb,Km,Jm';

    // 2. Balance, voucher savings & quick summary fields
    final balanceText = hideBalance
        ? 'Rp ------'
        : hasNoBalance
        ? 'Belum diisi'
        : SakuFormatters.rupiah(totalBalance);
    final safeText = hideBalance
        ? 'Saldo disembunyikan'
        : isIncomplete
        ? 'Sisa aman belum lengkap'
        : 'Sisa aman ${SakuFormatters.compactRupiah(safeToSpend)}';
    final expenseText = hideBalance
        ? 'Privasi aktif'
        : 'Keluar ${SakuFormatters.compactRupiah(monthlyExpense)}';
    final voucherText = hideBalance || monthlyVoucherSavings <= 0
        ? ''
        : 'Hemat ${SakuFormatters.compactRupiah(monthlyVoucherSavings)}';

    // 3. Savings goals list (prioritize highest-progress incomplete goals for cycling)
    final sortedGoals = <SavingsGoalModel>[
      ...savingsGoals.where((g) => !g.isCompleted).toList()
        ..sort((a, b) => b.progress.compareTo(a.progress)),
      ...savingsGoals.where((g) => g.isCompleted),
    ];
    final primaryGoal = sortedGoals.firstOrNull;
    final hasGoal = primaryGoal != null;
    final goalEntries = sortedGoals.take(5).map((g) {
      final pct = (g.progress * 100).round().clamp(0, 100);
      return WidgetSavingsGoalEntry(
        title: g.title,
        progressPct: pct,
        collectedText: hideBalance
            ? 'Rp ---'
            : SakuFormatters.compactRupiah(g.currentAmount),
        targetText: hideBalance
            ? '$pct% tercapai'
            : 'dari ${SakuFormatters.compactRupiah(g.targetAmount)}',
        iconKey: g.iconKey,
      );
    }).toList();

    final goalPct = primaryGoal != null
        ? (primaryGoal.progress * 100).round().clamp(0, 100)
        : 0;
    final goalCollected = primaryGoal == null
        ? 'Rp 0'
        : hideBalance
            ? 'Rp ---'
            : SakuFormatters.compactRupiah(primaryGoal.currentAmount);
    final goalTarget = primaryGoal == null
        ? 'Buat target di Rupopi'
        : hideBalance
            ? '$goalPct% tercapai'
            : 'dari ${SakuFormatters.compactRupiah(primaryGoal.targetAmount)}';

    // 4. Nearest unpaid bill / debt
    final unpaidBills = billsDebts
        .where((b) => b.status != SettlementStatus.paid)
        .toList()
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
    final nearestBill = unpaidBills.firstOrNull;
    final hasBill = nearestBill != null;
    var billDue = 'Semua tagihan aman';
    var billUrgent = false;
    if (nearestBill != null) {
      final todayStart = DateTime(ref.year, ref.month, ref.day);
      final dueStart = DateTime(
        nearestBill.dueDate.year,
        nearestBill.dueDate.month,
        nearestBill.dueDate.day,
      );
      final days = dueStart.difference(todayStart).inDays;
      billUrgent = days <= 2;
      final whenText = days < 0
          ? 'Terlambat ${days.abs()}h'
          : days == 0
              ? 'Hari ini'
              : '$days hari lagi';
      final amtText = hideBalance
          ? ''
          : ' - ${SakuFormatters.compactRupiah(nearestBill.remainingAmount)}';
      billDue = '$whenText$amtText';
    }

    // 5. Budget overview tile for bento 4x2 widget
    final activeBudgets = currentMonthBudgets
        .where((b) => b.limitAmount > 0)
        .toList();
    final hasBudgets = activeBudgets.isNotEmpty;
    var budgetPct = 0;
    var budgetWarning = false;
    var budgetTitle = 'Budget';
    var budgetSubtitle = 'Atur limit bulan ini';
    if (hasBudgets) {
      var totalLimit = 0.0;
      var totalSpent = 0.0;
      var alertCount = 0;
      for (final b in activeBudgets) {
        final spent = spendByCategory[b.categoryId] ?? 0;
        totalLimit += b.limitAmount;
        totalSpent += spent;
        final health = b.evaluateHealth(spent);
        if (health == BudgetHealth.warning || health == BudgetHealth.exceeded) {
          alertCount++;
        }
      }
      budgetPct = totalLimit > 0
          ? ((totalSpent / totalLimit) * 100).round().clamp(0, 100)
          : 0;
      budgetWarning = alertCount > 0 || budgetPct >= 80;
      budgetTitle = budgetWarning ? 'Budget ($alertCount)' : 'Budget';
      budgetSubtitle = hideBalance
          ? '$budgetPct% terpakai'
          : '$budgetPct% dari ${SakuFormatters.compactRupiah(totalLimit)}';
    }

    // 6. Pengeluaran harian 7 hari terakhir untuk grafik garis di widget.
    final todayDay = DateTime(ref.year, ref.month, ref.day);
    final windowStart = todayDay.subtract(const Duration(days: 6));
    final dailyTotals = List<int>.filled(7, 0);
    if (!hideBalance) {
      for (final tx in transactions) {
        if (!tx.isNetOutflow || tx.amount <= 0) continue;
        final txDay = DateTime(
          tx.occurredAt.year,
          tx.occurredAt.month,
          tx.occurredAt.day,
        );
        final idx = txDay.difference(windowStart).inDays;
        if (idx >= 0 && idx < 7) {
          dailyTotals[idx] += tx.amount.round();
        }
      }
    }
    final dailyLabels = [
      for (var i = 0; i < 7; i++)
        _weekdayShort[(windowStart.add(Duration(days: i)).weekday - 1) % 7],
    ].join(',');

    final hh = ref.hour.toString().padLeft(2, '0');
    final mm = ref.minute.toString().padLeft(2, '0');

    return HomeWidgetSnapshot(
      userName: firstName,
      hideBalance: hideBalance,
      totalBalanceText: balanceText,
      safeToSpendText: safeText,
      monthlyExpenseText: expenseText,
      voucherSavingsText: voucherText,
      streakDays: streak.currentStreakDays,
      streakLongestDays: streak.longestStreakDays,
      streakStatus: statusName,
      streakLoggedToday: streak.loggedToday,
      streakHeadline: streakHeadline,
      streakTagline: streakTagline,
      streakWideTagline: streakWideTagline,
      streakDaysMask: streakMask,
      streakDayLabels: dayLabelsCsv,
      hasSavingsGoal: hasGoal,
      savingsTitle: primaryGoal?.title ?? 'Belum ada target',
      savingsIconKey: primaryGoal?.iconKey ?? 'target',
      savingsProgressPct: goalPct,
      savingsCollectedText: goalCollected,
      savingsTargetText: goalTarget,
      savingsGoals: goalEntries,
      hasUpcomingBill: hasBill,
      billTitle: nearestBill?.title ?? 'Tagihan',
      billDueText: billDue,
      billIsUrgent: billUrgent,
      hasBudgets: hasBudgets,
      budgetUsedPct: budgetPct,
      budgetTitleText: budgetTitle,
      budgetSubtitleText: budgetSubtitle,
      budgetIsWarning: budgetWarning,
      updatedAtText: '$hh:$mm',
      dailyExpenses7d: dailyTotals,
      dailyLabels7d: dailyLabels,
      safeToSpendTight:
          !hideBalance &&
          !isIncomplete &&
          !hasNoBalance &&
          safeToSpend <= 200000,
    );
  }

  /// Key-value map written to `home_widget` native storage.
  Map<String, Object> toStorageMap() => <String, Object>{
    'rupopi_user_name': userName,
    'rupopi_hide_balance': hideBalance,
    'rupopi_total_balance_text': totalBalanceText,
    'rupopi_safe_to_spend_text': safeToSpendText,
    'rupopi_monthly_expense_text': monthlyExpenseText,
    'rupopi_voucher_savings_text': voucherSavingsText,
    'rupopi_streak_days': streakDays,
    'rupopi_streak_longest_days': streakLongestDays,
    'rupopi_streak_status': streakStatus,
    'rupopi_streak_logged_today': streakLoggedToday,
    'rupopi_streak_headline': streakHeadline,
    'rupopi_streak_tagline': streakTagline,
    'rupopi_streak_wide_tagline': streakWideTagline,
    'rupopi_streak_days_mask': streakDaysMask,
    'rupopi_streak_day_labels': streakDayLabels,
    'rupopi_savings_has_goal': hasSavingsGoal,
    'rupopi_savings_title': savingsTitle,
    'rupopi_savings_icon_key': savingsIconKey,
    'rupopi_savings_progress_pct': savingsProgressPct,
    'rupopi_savings_collected_text': savingsCollectedText,
    'rupopi_savings_target_text': savingsTargetText,
    'rupopi_savings_goals_json': savingsGoalsJson,
    'rupopi_bill_has_upcoming': hasUpcomingBill,
    'rupopi_bill_title': billTitle,
    'rupopi_bill_due_text': billDueText,
    'rupopi_bill_is_urgent': billIsUrgent,
    'rupopi_budget_has_items': hasBudgets,
    'rupopi_budget_used_pct': budgetUsedPct,
    'rupopi_budget_title_text': budgetTitleText,
    'rupopi_budget_subtitle_text': budgetSubtitleText,
    'rupopi_budget_is_warning': budgetIsWarning,
    'rupopi_daily_expenses_7d': dailyExpenses7dJson,
    'rupopi_daily_labels_7d': dailyLabels7d,
    'rupopi_safe_to_spend_tight': safeToSpendTight,
    'rupopi_updated_at': updatedAtText,
  };

  /// Stable fingerprint ignoring [updatedAtText] so unchanged financial data
  /// avoids redundant OS widget timeline reloads.
  String get contentFingerprint =>
      '$userName|$hideBalance|$totalBalanceText|$safeToSpendText|$monthlyExpenseText|$voucherSavingsText|'
      '$streakDays|$streakLongestDays|$streakStatus|$streakLoggedToday|$streakDaysMask|$streakDayLabels|'
      '$hasSavingsGoal|$savingsTitle|$savingsIconKey|$savingsProgressPct|$savingsCollectedText|$savingsTargetText|$savingsGoalsJson|'
      '$hasUpcomingBill|$billTitle|$billDueText|$billIsUrgent|'
      '$hasBudgets|$budgetUsedPct|$budgetTitleText|$budgetSubtitleText|$budgetIsWarning|'
      '$dailyExpenses7dJson|$dailyLabels7d|$safeToSpendTight';
}
