import 'dart:math' as math;

import '../data/transaction_model.dart';
import 'formatters.dart';
import 'insight_date_filter.dart';

enum InsightMetric { expense, income, remaining }

/// Uang masuk dan keluar satu bulan.
class MonthlyCashflowPoint {
  const MonthlyCashflowPoint({
    required this.month,
    required this.income,
    required this.expense,
  });

  /// [count] bulan yang berakhir di bulan [last].
  static List<MonthlyCashflowPoint> until(
    DateTime last,
    List<TransactionModel> transactions, {
    int count = 6,
  }) {
    final first = DateTime(last.year, last.month - count + 1);
    final income = List<double>.filled(count, 0);
    final expense = List<double>.filled(count, 0);
    for (final t in transactions) {
      final index =
          (t.occurredAt.year - first.year) * 12 +
          t.occurredAt.month -
          first.month;
      if (index < 0 || index >= count) continue;
      if (InsightSummary._isIncome(t)) income[index] += t.amount;
      if (InsightSummary._isExpense(t)) expense[index] += t.amount;
    }
    return [
      for (var i = 0; i < count; i++)
        MonthlyCashflowPoint(
          month: DateTime(first.year, first.month + i),
          income: income[i],
          expense: expense[i],
        ),
    ];
  }

  final DateTime month;
  final double income;
  final double expense;
}

/// Total satu kategori dalam satu periode, beserta periode sebelumnya.
class InsightCategory {
  const InsightCategory({
    required this.id,
    required this.amount,
    required this.share,
    required this.count,
    required this.previousAmount,
  });

  final String id;
  final double amount;

  /// Bagian dari total, 0 sampai 1.
  final double share;
  final int count;

  /// Null kalau periode sebelumnya tidak bisa dibandingkan.
  final double? previousAmount;
}

/// Hitungan di balik halaman Insight: garis harian yang terus bertambah,
/// pembanding di titik waktu yang sama, dan rincian per kategori.
class InsightSummary {
  const InsightSummary._({
    required this.filter,
    required this.start,
    required this.totalDays,
    required this.elapsedDays,
    required this.income,
    required this.expense,
    required this.savedToGoals,
    required this.voucherSavings,
    required this.voucherCount,
    required this.transactionCount,
    required this.expenseSeries,
    required this.incomeSeries,
    required this.previousExpenseSeries,
    required this.previousIncomeSeries,
    required this.expenseCategories,
    required this.incomeCategories,
    required this.busiestDay,
    required this.busiestAmount,
  });

  factory InsightSummary.from({
    required List<TransactionModel> transactions,
    required InsightDateFilter filter,
    DateTime? now,
  }) {
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);

    final current = transactions
        .where((t) => filter.matches(t.occurredAt))
        .toList();
    var start = filter.startDate ?? today;
    if (filter.startDate == null) {
      for (final t in current) {
        if (t.occurredAt.isBefore(start)) start = t.occurredAt;
      }
      start = DateTime(start.year, start.month, start.day);
    }
    final end = filter.endDate ?? today;
    final totalDays = math.max(
      1,
      InsightDateFilter.daysBetween(start, end) + 1,
    );
    // Catatan bertanggal nanti tetap ikut dihitung, jadi garisnya tidak boleh
    // berhenti sebelum catatan terakhir.
    var elapsed = InsightDateFilter.daysBetween(start, today) + 1;
    for (final t in current) {
      elapsed = math.max(
        elapsed,
        InsightDateFilter.daysBetween(start, t.occurredAt) + 1,
      );
    }
    elapsed = elapsed.clamp(1, totalDays);

    final previousFilter = filter.shifted(-1, ref);
    final previous = previousFilter == null
        ? const <TransactionModel>[]
        : transactions
              .where((t) => previousFilter.matches(t.occurredAt))
              .toList();
    final hasPrevious = previous.any(_isExpense) || previous.any(_isIncome);
    final previousDays = previousFilter?.lengthInDays ?? 0;
    final previousStart = previousFilter?.startDate ?? start;

    final expenseByDay = _perDay(current.where(_isExpense), start, totalDays);
    var busiest = 0;
    for (var i = 1; i < expenseByDay.length; i++) {
      if (expenseByDay[i] > expenseByDay[busiest]) busiest = i;
    }

    // Pembanding kategori berhenti di hari yang sama, seperti garisnya.
    final comparable = previous
        .where(
          (t) =>
              elapsed >= totalDays ||
              InsightDateFilter.daysBetween(previousStart, t.occurredAt) <
                  elapsed,
        )
        .toList();

    return InsightSummary._(
      filter: filter,
      start: start,
      totalDays: totalDays,
      elapsedDays: elapsed,
      income: _sum(current.where(_isIncome)),
      expense: _sum(current.where(_isExpense)),
      savedToGoals: _sum(
        current.where((t) => t.type == TransactionType.savings),
      ),
      voucherSavings: current
          .where(_hasVoucher)
          .fold(0.0, (sum, t) => sum + t.discountAmount),
      voucherCount: current.where(_hasVoucher).length,
      transactionCount: current.length,
      expenseSeries: _cumulative(expenseByDay, elapsed),
      incomeSeries: _cumulative(
        _perDay(current.where(_isIncome), start, totalDays),
        elapsed,
      ),
      previousExpenseSeries: hasPrevious
          ? _cumulative(
              _perDay(previous.where(_isExpense), previousStart, previousDays),
              previousDays,
            )
          : null,
      previousIncomeSeries: hasPrevious
          ? _cumulative(
              _perDay(previous.where(_isIncome), previousStart, previousDays),
              previousDays,
            )
          : null,
      expenseCategories: _byCategory(
        current,
        hasPrevious ? comparable : null,
        _isExpense,
      ),
      incomeCategories: _byCategory(
        current,
        hasPrevious ? comparable : null,
        _isIncome,
      ),
      busiestDay: expenseByDay[busiest] > 0
          ? DateTime(start.year, start.month, start.day + busiest)
          : null,
      busiestAmount: expenseByDay[busiest],
    );
  }

  final InsightDateFilter filter;
  final DateTime start;
  final int totalDays;

  /// Hari yang sudah lewat, termasuk hari ini.
  final int elapsedDays;
  final double income;
  final double expense;
  final double savedToGoals;
  final double voucherSavings;
  final int voucherCount;
  final int transactionCount;

  /// Jumlah berjalan per hari, dari hari pertama sampai [elapsedDays].
  final List<double> expenseSeries;
  final List<double> incomeSeries;

  /// Jumlah berjalan periode sebelumnya, atau null kalau belum ada datanya.
  final List<double>? previousExpenseSeries;
  final List<double>? previousIncomeSeries;
  final List<InsightCategory> expenseCategories;
  final List<InsightCategory> incomeCategories;
  final DateTime? busiestDay;
  final double busiestAmount;

  double get remaining => income - expense;
  bool get isRunning => elapsedDays < totalDays;
  double get dailyAverage => expense / elapsedDays;

  /// Bagian uang masuk yang sudah dipakai. Null kalau belum ada pemasukan.
  double? get spentShare => income > 0 ? expense / income : null;

  double total(InsightMetric metric) => switch (metric) {
    InsightMetric.expense => expense,
    InsightMetric.income => income,
    InsightMetric.remaining => remaining,
  };

  List<double> series(InsightMetric metric) => switch (metric) {
    InsightMetric.expense => expenseSeries,
    InsightMetric.income => incomeSeries,
    InsightMetric.remaining => _difference(incomeSeries, expenseSeries),
  };

  List<double>? previousSeries(InsightMetric metric) {
    final income = previousIncomeSeries;
    final expense = previousExpenseSeries;
    if (income == null || expense == null) return null;
    return switch (metric) {
      InsightMetric.expense => expense,
      InsightMetric.income => income,
      InsightMetric.remaining => _difference(income, expense),
    };
  }

  /// Nilai periode sebelumnya di titik waktu yang sama. Bulan yang sudah
  /// selesai dibandingkan utuh, walau jumlah harinya berbeda.
  double? previousAtSamePoint(InsightMetric metric) {
    final series = previousSeries(metric);
    if (series == null || series.isEmpty) return null;
    if (!isRunning) return series.last;
    return series[math.min(elapsedDays, series.length) - 1];
  }

  /// Nama periode pembanding, misalnya "November" atau "7 hari sebelumnya".
  String get previousName {
    final previous = filter.shifted(-1);
    if (previous == null) return '';
    if (filter.isMonth) {
      return SakuFormatters.monthLongName(previous.startDate!.month);
    }
    return '${filter.lengthInDays} hari sebelumnya';
  }

  DateTime dateAt(int dayIndex) =>
      DateTime(start.year, start.month, start.day + dayIndex);

  static bool _isExpense(TransactionModel t) => t.isNetOutflow;

  static bool _isIncome(TransactionModel t) =>
      t.type == TransactionType.income && !t.isEntrusted;

  static bool _hasVoucher(TransactionModel t) =>
      !t.isEntrusted && t.discountAmount > 0;

  static double _sum(Iterable<TransactionModel> items) =>
      items.fold(0.0, (sum, t) => sum + t.amount);

  static List<double> _perDay(
    Iterable<TransactionModel> items,
    DateTime start,
    int days,
  ) {
    final result = List<double>.filled(math.max(1, days), 0);
    for (final t in items) {
      final index = InsightDateFilter.daysBetween(start, t.occurredAt);
      if (index >= 0 && index < result.length) result[index] += t.amount;
    }
    return result;
  }

  static List<double> _cumulative(List<double> perDay, int days) {
    var running = 0.0;
    return [
      for (var i = 0; i < math.min(days, perDay.length); i++)
        running += perDay[i],
    ];
  }

  static List<double> _difference(List<double> a, List<double> b) => [
    for (var i = 0; i < math.min(a.length, b.length); i++) a[i] - b[i],
  ];

  static List<InsightCategory> _byCategory(
    List<TransactionModel> current,
    List<TransactionModel>? previous,
    bool Function(TransactionModel) test,
  ) {
    final amounts = <String, double>{};
    final counts = <String, int>{};
    for (final t in current.where(test)) {
      amounts[t.categoryId] = (amounts[t.categoryId] ?? 0) + t.amount;
      counts[t.categoryId] = (counts[t.categoryId] ?? 0) + 1;
    }
    final before = <String, double>{};
    for (final t in previous?.where(test) ?? const <TransactionModel>[]) {
      before[t.categoryId] = (before[t.categoryId] ?? 0) + t.amount;
    }
    final total = amounts.values.fold(0.0, (sum, v) => sum + v);
    return [
      for (final entry in amounts.entries)
        InsightCategory(
          id: entry.key,
          amount: entry.value,
          share: total > 0 ? entry.value / total : 0,
          count: counts[entry.key]!,
          previousAmount: previous == null ? null : before[entry.key] ?? 0,
        ),
    ]..sort((a, b) => b.amount.compareTo(a.amount));
  }
}
