import 'package:flutter_test/flutter_test.dart';
import 'package:sakuflow/src/components/providers/index.dart';
import 'package:sakuflow/src/data/index.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_firebase.dart';

/// Budget yang diteruskan dari bulan sebelumnya.
void main() {
  BudgetModel budget(String id, String category, String month, double limit) =>
      BudgetModel(
        id: id,
        categoryId: category,
        monthKey: month,
        limitAmount: limit,
      );

  group('budget yang berlaku di satu bulan', () {
    List<(String, String, double)> active(
      String month,
      List<BudgetModel> budgets,
    ) => [
      for (final b in BudgetModel.activeIn(month, budgets))
        (b.categoryId, b.monthKey, b.limitAmount),
    ];

    test('memakai batas bulan lalu, juga saat berganti tahun', () {
      expect(
        active('2027-01', [budget('a', 'food', '2026-12', 1500000)]),
        [('food', '2027-01', 1500000.0)],
      );
    });

    test('yang terakhir diatur menang, walau ada bulan yang terlewat', () {
      expect(
        active('2027-03', [
          budget('b', 'food', '2026-12', 1500000),
          budget('a', 'food', '2026-10', 900000),
          budget('c', 'transport', '2027-01', 400000),
        ]),
        [
          ('food', '2027-03', 1500000.0),
          ('transport', '2027-03', 400000.0),
        ],
      );
    });

    test('batas bulan ini tidak kalah oleh bulan lalu atau bulan depan', () {
      expect(
        active('2027-01', [
          budget('a', 'food', '2026-12', 1500000),
          budget('b', 'food', '2027-01', 1200000),
          budget('c', 'food', '2027-02', 700000),
        ]),
        [('food', '2027-01', 1200000.0)],
      );
    });

    test('tidak berlaku surut ke bulan sebelum diatur', () {
      expect(active('2026-11', [budget('a', 'food', '2026-12', 1)]), isEmpty);
    });
  });

  group('di aplikasi', () {
    late FakeCloud cloud;
    late FakePhoneCloud phone;
    late String uid;
    final now = DateTime.now();
    String monthsAgo(int count) =>
        SakuFormatters.monthKey(DateTime(now.year, now.month - count));

    setUp(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      cloud = FakeCloud();
      phone = await cloud.newPhone();
      final made = await phone.auth.createUserWithEmailAndPassword(
        email: 'uji@contoh.id',
        password: 'rahasia123',
      );
      uid = made.user!.uid;
    });

    Future<void> saveOld(BudgetModel b) => phone.firestore
        .collection('users')
        .doc(uid)
        .collection('budgets')
        .doc(b.id)
        .set(b.toFirestore());

    Set<String> budgetIds() => {
      for (final path in cloud.pathsUnder('users/$uid/budgets'))
        path.split('/').last,
    };

    Object? cloudLimit(String id) =>
        cloud.docs['users/$uid/budgets/$id']!['limitAmount'];

    Future<FinanceProvider> openApp() async {
      final app = FinanceProvider(
        repository: FinanceRepository(
          firestore: phone.firestore,
          auth: phone.auth,
        ),
      );
      await app.initialize();
      return app;
    }

    test('tetap dipotong dari Sisa Aman tanpa menulis apa pun', () async {
      await saveOld(budget('lama', 'food', monthsAgo(1), 1500000));
      final app = await openApp();
      await app.updateWalletBalance('starter-bank', 4000000);

      final active = app.currentMonthBudgets.single;
      expect(active.limitAmount, 1500000);
      expect(active.monthKey, app.currentMonthKey);
      expect(app.safeToSpendSummary.safeToSpend, 2500000);
      expect(budgetIds(), {'lama'});
    });

    test('tetap memperingatkan kalau belanja bulan ini lewat', () async {
      await saveOld(budget('lama', 'food', monthsAgo(1), 100000));
      final app = await openApp();
      await app.addTransaction(
        walletId: 'starter-bank',
        title: 'Makan siang',
        categoryId: 'food',
        type: TransactionType.expense,
        amount: 120000,
      );
      expect(app.budgetAlertCount, 1);
      expect(app.activeAlerts.single.isCritical, isTrue);
    });

    test('mengubahnya tidak ikut mengubah batas bulan lalu', () async {
      await saveOld(budget('lama', 'food', monthsAgo(1), 1500000));
      final app = await openApp();
      await app.upsertBudget(categoryId: 'food', limitAmount: 2000000);
      await app.upsertBudget(categoryId: 'food', limitAmount: 1800000);

      expect(app.currentMonthBudgets.single.limitAmount, 1800000);
      expect(cloudLimit('lama'), 1500000);
      // Perubahan kedua memakai dokumen yang sama, bukan membuat satu lagi.
      expect(budgetIds(), hasLength(2));
    });

    test('Susun Ulang juga hanya mengurangi batas bulan ini', () async {
      await saveOld(budget('lama', 'food', monthsAgo(1), 1500000));
      final app = await openApp();
      await app.applyReplanAdjustments(
        delayDays: 0,
        budgetTrimById: {app.currentMonthBudgets.single.id: 500000},
      );
      expect(app.currentMonthBudgets.single.limitAmount, 1000000);
      expect(cloudLimit('lama'), 1500000);
    });

    test('yang dihapus tidak muncul lagi dari bulan lama', () async {
      await saveOld(budget('lama', 'food', monthsAgo(1), 1500000));
      await saveOld(budget('lebih-lama', 'food', monthsAgo(2), 900000));
      await saveOld(budget('lain', 'transport', monthsAgo(1), 400000));
      final app = await openApp();
      await app.deleteBudget(
        app.currentMonthBudgets.firstWhere((b) => b.categoryId == 'food').id,
      );
      expect(app.currentMonthBudgets.single.categoryId, 'transport');

      final again = await openApp();
      expect(again.currentMonthBudgets.single.categoryId, 'transport');
      expect(budgetIds(), {'lain'});
    });
  });
}
