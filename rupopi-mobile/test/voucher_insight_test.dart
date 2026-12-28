import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/components/molecules/voucher_ticket.dart';
import 'package:sakuflow/src/components/organisms/voucher_insight_page.dart';
import 'package:sakuflow/src/components/providers/finance_provider.dart';
import 'package:sakuflow/src/components/templates/insight_template.dart';
import 'package:sakuflow/src/data/transaction_model.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/insight_date_filter.dart';
import 'package:sakuflow/src/lib/insight_summary.dart';
import 'package:sakuflow/src/lib/voucher_insight.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  var nextId = 0;
  TransactionModel tx(
    DateTime at,
    double amount, {
    double discount = 0,
    String category = 'food',
    TransactionType type = TransactionType.expense,
  }) => TransactionModel(
    id: 'v${nextId++}',
    title: 'Catatan',
    amount: amount,
    type: type,
    categoryId: category,
    walletId: 'w1',
    occurredAt: at,
    discountAmount: discount,
  );

  final now = DateTime(2026, 12, 25, 11);
  VoucherInsight december(List<TransactionModel> items) => VoucherInsight.from(
    transactions: items,
    summary: InsightSummary.from(
      transactions: items,
      filter: InsightDateFilter.forMonth(2026, 12, now),
      now: now,
    ),
  );

  group('VoucherInsight', () {
    test('potongan dihitung dari harga asli', () {
      final insight = december([
        tx(DateTime(2026, 12, 17), 2012, discount: 38988),
        tx(DateTime(2026, 12, 18), 145600),
        tx(DateTime(2026, 11, 18), 9000, discount: 1000),
      ]);
      expect(insight.items.length, 1);
      expect(insight.saved, 38988);
      expect(insight.paid, 2012);
      expect(insight.originalPrice, 41000);
      expect(insight.savedShare, closeTo(0.951, 0.001));
    });

    test('pengeluaran turun berarti beneran hemat', () {
      final insight = december([
        tx(DateTime(2026, 11, 5), 500000),
        tx(DateTime(2026, 12, 5), 300000, discount: 50000),
      ]);
      expect(insight.outcome, VoucherOutcome.saving);
      expect(insight.reason, contains('turun Rp 200.000 dari November'));
      expect(insight.reason, contains('Rp 50.000 di antaranya berkat voucher'));
    });

    test('turun hanya karena voucher disebut apa adanya', () {
      final insight = december([
        tx(DateTime(2026, 11, 5), 500000),
        tx(DateTime(2026, 12, 5), 480000, discount: 50000),
      ]);
      expect(insight.outcome, VoucherOutcome.saving);
      expect(insight.reason, contains('Tanpa voucher, malah naik Rp 30.000'));
    });

    test('pengeluaran naik berarti belum hemat walau pakai voucher', () {
      final insight = december([
        tx(DateTime(2026, 11, 5), 300000),
        tx(DateTime(2026, 12, 5), 420000, discount: 60000),
      ]);
      expect(insight.outcome, VoucherOutcome.notSaving);
      expect(insight.title, 'Belum hemat');
      expect(insight.reason, contains('tetap naik Rp 120.000'));
      expect(insight.reason, contains('memotong Rp 60.000'));
    });

    test('pengeluaran yang hampir sama dianggap imbang', () {
      final insight = december([
        tx(DateTime(2026, 11, 5), 300000),
        tx(DateTime(2026, 12, 5), 300500, discount: 20000),
      ]);
      expect(insight.outcome, VoucherOutcome.even);
    });

    test('bulan pertama dinilai dari laju uang masuk', () {
      final income = tx(
        DateTime(2026, 12, 1),
        1000000,
        type: TransactionType.income,
        category: 'salary',
      );
      final calm = december([
        income,
        tx(DateTime(2026, 12, 5), 50000, discount: 10000),
      ]);
      expect(calm.outcome, VoucherOutcome.saving);
      expect(calm.reason, contains('Baru 5% uang masuk'));

      final fast = december([
        income,
        tx(DateTime(2026, 12, 5), 950000, discount: 10000),
      ]);
      expect(fast.outcome, VoucherOutcome.notSaving);
    });

    test('tanpa pembanding tidak dipaksa menyimpulkan', () {
      final insight = december([
        tx(DateTime(2026, 12, 5), 50000, discount: 10000),
      ]);
      expect(insight.outcome, VoucherOutcome.unknown);
      expect(insight.habit, isNull);
    });

    test('voucher yang bikin belanja membesar ikut disebut', () {
      final insight = december([
        tx(DateTime(2026, 11, 2), 900000, category: 'bills'),
        for (var day = 1; day <= 3; day++)
          tx(DateTime(2026, 12, day), 20000.0 + day * 1000),
        // Kategori lain dan belanja di luar 90 hari tidak ikut jadi pembanding.
        tx(DateTime(2026, 12, 4), 5000, category: 'transport'),
        tx(DateTime(2026, 6, 4), 500000),
        tx(DateTime(2026, 12, 10), 80000, discount: 15000),
      ]);
      expect(insight.habit!.usualPaid, 22000);
      expect(insight.habit!.averagePaid, 80000);
      expect(insight.habit!.isBigger, isTrue);
      expect(insight.outcome, VoucherOutcome.saving);
      expect(insight.reason, contains('bayar lebih banyak dari biasanya'));
    });

    test('ringkasan bulanan mulai dari voucher pertama', () {
      final months = VoucherInsight.monthly([
        tx(DateTime(2026, 10, 5), 1000, discount: 5000),
        tx(DateTime(2026, 12, 5), 1000, discount: 7000),
      ], DateTime(2026, 12));
      expect(months.map((m) => m.month.month), [10, 11, 12]);
      expect(months.map((m) => m.saved), [5000, 0, 7000]);
    });
  });

  testWidgets('tiket voucher di Insight membuka rinciannya', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final finance = FinanceProvider();
    await finance.initialize();
    final wallet = finance.wallets.first;
    await finance.addTransaction(
      walletId: wallet.id,
      title: 'KFC Mega Mall',
      categoryId: 'food',
      type: TransactionType.expense,
      amount: 2012,
      discountAmount: 38988,
    );
    await tester.pumpWidget(
      ChangeNotifierProvider<FinanceProvider>.value(
        value: finance,
        child: MaterialApp(
          theme: SakuTheme.buildTheme(),
          home: InsightTemplate(
            activeTab: InsightTab.statistics,
            onTabChanged: (_) {},
            dateFilter: InsightDateFilter.thisMonth(),
            onDateFilterChanged: (_) {},
            transactions: finance.transactions,
            walletsById: finance.walletsById,
            onDeleteTransaction: finance.deleteTransaction,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byType(VoucherTicket));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(VoucherTicket));
    await tester.pumpAndSettle();
    expect(find.byType(VoucherInsightPage), findsOneWidget);
    expect(find.text('Hemat Voucher'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('KFC Mega Mall'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(VoucherInsightPage),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('KFC Mega Mall'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
