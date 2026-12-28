import 'package:flutter_test/flutter_test.dart';
import 'package:sakuflow/src/data/category_catalog.dart';
import 'package:sakuflow/src/data/transaction_model.dart';
import 'package:sakuflow/src/lib/insight_date_filter.dart';
import 'package:sakuflow/src/lib/ride_summary.dart';
import 'package:sakuflow/src/lib/voice_transaction_parser.dart';

void main() {
  const parser = LocalIndonesianVoiceParser();

  group('kategori ojol dari suara', () {
    const income = TransactionType.income;
    const expense = TransactionType.expense;
    final cases = <(String, TransactionType, double, String)>[
      ('narik 150 ribu', income, 150000, CategoryCatalog.rideIncomeId),
      ('hasil narik hari ini 230 ribu', income, 230000, 'ride_income'),
      ('dapet narik grab 85 ribu', income, 85000, 'ride_income'),
      ('ngojek dapat 120 ribu', income, 120000, 'ride_income'),
      ('bensin narik 30 ribu', expense, 30000, CategoryCatalog.rideCostId),
      ('isi bensin buat narik 25 ribu', expense, 25000, 'ride_cost'),
      ('narik ke bandara 60 ribu', income, 60000, 'ride_income'),
      ('kuota narik 50 ribu', expense, 50000, 'ride_cost'),
      // Penumpang dan pengeluaran biasa tidak ikut berubah.
      ('ngojek ke kantor 15 ribu', expense, 15000, 'transport'),
      ('naik gojek 18 ribu', expense, 18000, 'transport'),
      ('beli bensin 20 ribu', expense, 20000, 'transport'),
    ];
    for (final (said, type, amount, category) in cases) {
      test(said, () {
        final result = parser.parseSync(said, wallets: const []);
        expect(result.type, type);
        expect(result.amount, amount);
        expect(result.categoryId, category);
      });
    }

    test('narik uang tetap dianggap tarik tunai', () {
      final result = parser.parseSync('narik uang 200 ribu', wallets: const []);
      expect(result.type, TransactionType.transfer);
    });
  });

  test('bersih narik dihitung dari kategori ojol saja', () {
    TransactionModel tx(
      String id,
      String category,
      TransactionType type,
      double amount,
      DateTime at,
    ) => TransactionModel(
      id: id,
      walletId: 'w',
      title: id,
      categoryId: category,
      type: type,
      amount: amount,
      occurredAt: at,
    );
    final day = DateTime(2026, 12, 5, 10);
    final ride = RideSummary.from(
      transactions: [
        tx('a', 'ride_income', TransactionType.income, 150000, day),
        tx(
          'b',
          'ride_income',
          TransactionType.income,
          90000,
          day.add(const Duration(hours: 5)),
        ),
        tx(
          'c',
          'ride_income',
          TransactionType.income,
          160000,
          day.add(const Duration(days: 1)),
        ),
        tx('d', 'ride_cost', TransactionType.expense, 60000, day),
        tx('e', 'transport', TransactionType.expense, 45000, day),
        tx(
          'f',
          'ride_income',
          TransactionType.income,
          999000,
          DateTime(2026, 11, 30),
        ),
      ],
      filter: InsightDateFilter.thisMonth(DateTime(2026, 12, 10)),
    );
    expect(ride.income, 400000);
    expect(ride.cost, 60000);
    expect(ride.net, 340000);
    expect(ride.workDays, 2);
    expect(ride.netPerDay, 170000);
  });

  test('kategori lama tidak bergeser', () {
    expect(CategoryCatalog.byId('tidak_ada').id, 'other_expense');
    expect(CategoryCatalog.incomeCategories.last.id, 'other_income');
    expect(
      CategoryCatalog.inferCategoryFromText('SPBU Pertamina Pertalite'),
      'transport',
    );
  });
}
