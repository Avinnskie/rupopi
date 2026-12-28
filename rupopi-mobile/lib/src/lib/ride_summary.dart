import '../data/category_catalog.dart';
import '../data/transaction_model.dart';
import 'insight_date_filter.dart';

/// Hasil narik ojol satu periode: pendapatan, modal, dan bersihnya.
class RideSummary {
  const RideSummary({
    required this.income,
    required this.cost,
    required this.workDays,
  });

  factory RideSummary.from({
    required List<TransactionModel> transactions,
    required InsightDateFilter filter,
  }) {
    var income = 0.0;
    var cost = 0.0;
    final days = <DateTime>{};
    for (final t in transactions) {
      if (t.isEntrusted || !filter.matches(t.occurredAt)) continue;
      if (t.type == TransactionType.income &&
          t.categoryId == CategoryCatalog.rideIncomeId) {
        income += t.amount;
        final at = t.occurredAt;
        days.add(DateTime(at.year, at.month, at.day));
      } else if (t.type == TransactionType.expense &&
          t.categoryId == CategoryCatalog.rideCostId) {
        cost += t.amount;
      }
    }
    return RideSummary(income: income, cost: cost, workDays: days.length);
  }

  final double income;
  final double cost;

  /// Jumlah hari yang ada hasil nariknya.
  final int workDays;

  double get net => income - cost;
  double get netPerDay => workDays == 0 ? 0 : net / workDays;
  bool get isEmpty => income == 0 && cost == 0;
}
