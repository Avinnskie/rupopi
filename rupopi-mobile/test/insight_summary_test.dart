import 'package:flutter_test/flutter_test.dart';
import 'package:sakuflow/src/data/transaction_model.dart';
import 'package:sakuflow/src/lib/insight_date_filter.dart';
import 'package:sakuflow/src/lib/insight_summary.dart';

void main() {
  var nextId = 0;
  TransactionModel tx(
    DateTime at,
    double amount, {
    TransactionType type = TransactionType.expense,
    String category = 'food',
    double discount = 0,
    bool entrusted = false,
  }) => TransactionModel(
    id: 't${nextId++}',
    title: 'Catatan',
    amount: amount,
    type: type,
    categoryId: category,
    walletId: 'w1',
    occurredAt: at,
    discountAmount: discount,
    isEntrusted: entrusted,
  );

  final now = DateTime(2026, 12, 10, 14);
  final december = InsightDateFilter.forMonth(2026, 12, now);

  group('InsightSummary', () {
    test(
      'garis berjalan berhenti di hari ini dan dibandingkan di hari yang sama',
      () {
        final summary = InsightSummary.from(
          transactions: [
            tx(DateTime(2026, 12, 1, 9), 100000),
            tx(DateTime(2026, 12, 3, 9), 50000, category: 'transport'),
            tx(DateTime(2026, 12, 3, 20), 25000),
            tx(
              DateTime(2026, 12, 2),
              1000000,
              type: TransactionType.income,
              category: 'salary',
            ),
            tx(DateTime(2026, 11, 5), 200000),
            tx(DateTime(2026, 11, 10, 23, 30), 100000, category: 'transport'),
            tx(DateTime(2026, 11, 11), 900000),
          ],
          filter: december,
          now: now,
        );

        expect(summary.totalDays, 31);
        expect(summary.elapsedDays, 10);
        expect(summary.isRunning, isTrue);
        expect(summary.expenseSeries.length, 10);
        expect(summary.expenseSeries.take(3), [100000, 100000, 175000]);
        expect(summary.expenseSeries.last, 175000);
        expect(summary.income, 1000000);
        expect(summary.remaining, 825000);
        expect(summary.dailyAverage, 17500);
        expect(summary.spentShare, closeTo(0.175, 1e-9));

        // Yang terjadi setelah 10 November belum ikut dibandingkan.
        expect(summary.previousAtSamePoint(InsightMetric.expense), 300000);
        expect(summary.previousSeries(InsightMetric.expense)!.last, 1200000);
        expect(summary.previousName, 'November');

        expect(summary.busiestDay, DateTime(2026, 12, 1));
        expect(summary.busiestAmount, 100000);
        expect(summary.expenseCategories.first.id, 'food');
        expect(summary.expenseCategories.first.amount, 125000);
        expect(summary.expenseCategories.first.count, 2);
        expect(summary.expenseCategories.first.previousAmount, 200000);
        expect(summary.expenseCategories.last.previousAmount, 100000);
      },
    );

    test('bulan yang sudah selesai dibandingkan utuh', () {
      final summary = InsightSummary.from(
        transactions: [
          tx(DateTime(2026, 11, 30, 22), 40000),
          tx(DateTime(2026, 10, 31, 22), 70000),
        ],
        filter: InsightDateFilter.forMonth(2026, 11, now),
        now: now,
      );
      expect(summary.isRunning, isFalse);
      expect(summary.elapsedDays, 30);
      // 31 Oktober tidak punya pasangan di November, tapi tetap dihitung.
      expect(summary.previousAtSamePoint(InsightMetric.expense), 70000);
      expect(summary.expenseCategories.single.previousAmount, 70000);
    });

    test(
      'uang titipan, transfer sendiri, dan tabungan tidak dihitung belanja',
      () {
        final summary = InsightSummary.from(
          transactions: [
            tx(
              DateTime(2026, 12, 4),
              500000,
              type: TransactionType.income,
              entrusted: true,
            ),
            tx(
              DateTime(2026, 12, 4),
              300000,
              type: TransactionType.savings,
              category: 'savings_out',
            ),
            tx(DateTime(2026, 12, 5), 20000, discount: 5000),
          ],
          filter: december,
          now: now,
        );
        expect(summary.income, 0);
        expect(summary.expense, 20000);
        expect(summary.savedToGoals, 300000);
        expect(summary.voucherSavings, 5000);
        expect(summary.voucherCount, 1);
        expect(summary.spentShare, isNull);
      },
    );

    test('tanpa catatan tidak menghasilkan pembanding atau hari teramai', () {
      final summary = InsightSummary.from(
        transactions: const [],
        filter: december,
        now: now,
      );
      expect(summary.transactionCount, 0);
      expect(summary.previousAtSamePoint(InsightMetric.remaining), isNull);
      expect(summary.busiestDay, isNull);
      expect(summary.expenseCategories, isEmpty);
    });

    test('grafik bulanan melewati pergantian tahun', () {
      final months = MonthlyCashflowPoint.until(DateTime(2027, 2), [
        tx(DateTime(2026, 9, 1), 10000),
        tx(DateTime(2026, 12, 31, 23, 59), 20000),
        tx(DateTime(2027, 2, 1), 30000),
        tx(DateTime(2026, 8, 31), 99000),
      ]);
      expect(months.map((m) => m.month.month), [9, 10, 11, 12, 1, 2]);
      expect(months.map((m) => m.expense), [10000, 0, 0, 20000, 0, 30000]);
    });
  });

  group('InsightDateFilter.shifted', () {
    test('bulan mundur melewati Januari dan tidak bisa maju ke masa depan', () {
      final january = InsightDateFilter.forMonth(2027, 1, DateTime(2027, 1, 5));
      final before = january.shifted(-1, DateTime(2027, 1, 5))!;
      expect(before.startDate, DateTime(2026, 12));
      expect(before.matches(DateTime(2026, 12, 31, 23, 59)), isTrue);
      expect(before.canMoveForward(DateTime(2027, 1, 5)), isTrue);
      expect(january.canMoveForward(DateTime(2027, 1, 5)), isFalse);
    });

    test('tujuh hari terakhir mundur tujuh hari penuh', () {
      final week = InsightDateFilter.last7Days(now);
      final before = week.shifted(-1, now)!;
      expect(before.lengthInDays, 7);
      expect(before.matches(DateTime(2026, 12, 3, 23, 59)), isTrue);
      expect(before.matches(DateTime(2026, 12, 4)), isFalse);
      expect(before.matches(DateTime(2026, 11, 27)), isTrue);
    });

    test('semua waktu tidak punya periode sebelumnya', () {
      expect(const InsightDateFilter.allTime().shifted(-1, now), isNull);
    });
  });
}
