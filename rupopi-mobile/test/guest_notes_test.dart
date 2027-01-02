import 'package:flutter_test/flutter_test.dart';
import 'package:sakuflow/src/components/providers/index.dart';
import 'package:sakuflow/src/data/index.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_firebase.dart';

/// Memindahkan catatan mode tamu ke akun yang baru masuk.
void main() {
  late FakeCloud cloud;
  late FakePhoneCloud phone;
  final demo = DemoSeedData.createInitialSnapshot();
  final demoBank = demo.wallets.first;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    cloud = FakeCloud();
    phone = await cloud.newPhone();
  });

  FinanceProvider open() => FinanceProvider(
    repository: FinanceRepository(firestore: phone.firestore, auth: phone.auth),
  );

  Future<FinanceProvider> guest() async {
    final app = open();
    await app.initialize();
    expect(app.isCloudSyncActive, isFalse);
    return app;
  }

  Future<FinanceProvider> signedIn({bool isNew = true}) async {
    isNew
        ? await phone.auth.createUserWithEmailAndPassword(
            email: 'uji@contoh.id',
            password: 'rahasia123',
          )
        : await phone.auth.signInWithEmailAndPassword(
            email: 'uji@contoh.id',
            password: 'rahasia123',
          );
    final app = open();
    await app.initialize();
    return app;
  }

  Future<TransactionModel> spend(
    FinanceProvider app,
    String walletId,
    double amount,
  ) => app.addTransaction(
    walletId: walletId,
    title: 'Belanja',
    categoryId: 'food',
    type: TransactionType.expense,
    amount: amount,
  );

  test('yang hanya melihat contoh tidak ditawari apa pun', () async {
    await guest();
    final app = await signedIn();
    expect(app.guestNotes, isNull);
  });

  test('saldo contoh tidak ikut, hanya perubahan dari catatan sendiri', () async {
    final before = await guest();
    await spend(before, demoBank.id, 25000);
    await before.deleteTransaction(demo.transactions.first.id);

    final app = await signedIn();
    expect(app.guestNotes!.summary, '1 catatan dan 1 dompet');
    await app.moveGuestNotes();
    expect(app.transactions.single.amount, 25000);
    final wallet = app.wallets.firstWhere((w) => w.name == demoBank.name);
    expect(wallet.balance, -25000);
    expect(wallet.id, isNot(demoBank.id));
    expect(app.transactions.single.walletId, wallet.id);
    // Dompet awal yang kosong digantikan oleh dompetnya sendiri.
    expect(app.wallets, hasLength(1));
  });

  test('dompet, tabungan, tagihan, dan titipan pindah beserta hubungannya', () async {
    final before = await guest();
    final own = await before.addWallet(
      name: 'Jago Harian',
      type: WalletType.bank,
      accountSuffix: '',
      initialBalance: 900000,
      theme: WalletCardTheme.violet,
    );
    await before.updateWalletBalance(demoBank.id, 500000);
    await before.addTransaction(
      walletId: demoBank.id,
      destinationWalletId: own.id,
      title: 'Pindah',
      categoryId: 'other_expense',
      type: TransactionType.transfer,
      amount: 100000,
    );
    final goal = await before.addSavingsGoal(
      title: 'Laptop kerja',
      targetAmount: 8000000,
      colorHex: '#FFC546',
      iconKey: 'laptop',
    );
    await before.contributeToSavingsGoal(
      goalId: goal.id,
      walletId: own.id,
      amount: 200000,
    );
    final bill = await before.addBillDebt(
      kind: BillDebtKind.bill,
      title: 'Kos',
      counterparty: 'Bu Tini',
      amount: 600000,
      dueDate: DateTime(2027, 1, 5),
    );
    await before.settleBillDebt(
      id: bill.id,
      walletId: own.id,
      customAmount: 150000,
    );
    await before.addEntrustedFund(
      walletId: own.id,
      title: 'Kado',
      ownerName: 'Raka',
      purpose: EntrustedPurpose.other,
      amount: 50000,
    );
    await before.upsertBudget(categoryId: 'food', limitAmount: 777000);

    final app = await signedIn();
    await app.moveGuestNotes();
    double balanceOf(String name) =>
        app.wallets.firstWhere((w) => w.name == name).balance;
    expect(balanceOf('Jago Harian'), 700000);
    expect(balanceOf(demoBank.name), 400000);
    expect(app.transactions, hasLength(4));
    expect(app.savingsGoals.single.currentAmount, 200000);
    expect(app.savingsGoals.single.contributions, hasLength(1));
    expect(app.billsDebts.single.paidAmount, 150000);
    expect(app.entrustedFunds.single.title, 'Kado');
    expect(app.budgets.single.limitAmount, 777000);

    // Hubungannya masih utuh: menghapus pembayaran mengembalikan tagihannya.
    TransactionModel find(String title) =>
        app.transactions.firstWhere((t) => t.title.contains(title));
    await app.deleteTransaction(find('Kos').id);
    expect(app.billsDebts.single.status, SettlementStatus.pending);
    await app.deleteTransaction(find('Laptop').id);
    expect(app.savingsGoals.single.currentAmount, 0);
    await app.deleteTransaction(find('Kado').id);
    expect(app.entrustedFunds, isEmpty);

    // Mode tamu kembali berisi contoh saja.
    expect(app.guestNotes, isNull);
    await phone.auth.signOut();
    final again = await guest();
    expect(again.transactions, hasLength(demo.transactions.length));
    expect(again.wallets, hasLength(demo.wallets.length));
  });

  test('isi akun yang sudah ada tidak tertimpa', () async {
    final first = await signedIn();
    await first.updateWalletBalance('starter-bank', 2000000);
    await spend(first, 'starter-bank', 10000);
    await first.upsertBudget(categoryId: 'food', limitAmount: 400000);
    await phone.auth.signOut();

    final before = await guest();
    await before.upsertBudget(categoryId: 'food', limitAmount: 999000);
    await spend(before, demoBank.id, 5000);

    final app = await signedIn(isNew: false);
    await app.moveGuestNotes();
    expect(app.walletsById['starter-bank']!.balance, 1990000);
    expect(app.transactions, hasLength(2));
    expect(app.budgets.single.limitAmount, 400000);
  });

  test('budget akun dari bulan lalu tidak diganti budget tamu', () async {
    await signedIn();
    final now = DateTime.now();
    final lastMonth = BudgetModel(
      id: 'lama',
      categoryId: 'food',
      monthKey: SakuFormatters.monthKey(DateTime(now.year, now.month - 1)),
      limitAmount: 400000,
    );
    await phone.firestore
        .collection('users')
        .doc(phone.auth.currentUser!.uid)
        .collection('budgets')
        .doc(lastMonth.id)
        .set(lastMonth.toFirestore());
    await phone.auth.signOut();

    final before = await guest();
    await before.upsertBudget(categoryId: 'food', limitAmount: 999000);
    await before.upsertBudget(categoryId: 'health', limitAmount: 300000);

    final app = await signedIn(isNew: false);
    await app.moveGuestNotes();
    expect(
      {for (final b in app.currentMonthBudgets) b.categoryId: b.limitAmount},
      {'food': 400000.0, 'health': 300000.0},
    );
  });

  test('terputus di tengah jalan: bisa diulang tanpa dobel', () async {
    final before = await guest();
    final own = await before.addWallet(
      name: 'Dana Pribadi',
      type: WalletType.ewallet,
      accountSuffix: '',
      initialBalance: 300000,
      theme: WalletCardTheme.mint,
    );
    await spend(before, own.id, 20000);
    await spend(before, own.id, 30000);

    final app = await signedIn();
    cloud.rejects = (path, next) =>
        path.contains('/wallets/') && next?['name'] == 'Dana Pribadi';
    await expectLater(app.moveGuestNotes(), throwsA(isA<SaveFailure>()));
    expect(app.guestNotes, isNotNull);

    cloud.rejects = null;
    await app.moveGuestNotes();
    expect(app.transactions, hasLength(2));
    expect(
      app.wallets.firstWhere((w) => w.name == 'Dana Pribadi').balance,
      250000,
    );
    expect(app.guestNotes, isNull);
  });

  test('catatan yang banyak dikirim dalam beberapa kiriman', () async {
    final before = await guest();
    for (var i = 0; i < 230; i++) {
      await spend(before, demoBank.id, 1000);
    }
    final app = await signedIn();
    await app.moveGuestNotes();
    // Seluruh 230 transaksi berada di bulan berjalan, sehingga jendela aktif
    // memuat 100% tanpa pemotongan dan seluruh hitungan tetap akurat.
    expect(app.transactions, hasLength(230));
    expect(app.totalTransactionCount, 230);
    expect(app.totalAllTimeExpense, 230000);
    expect(app.currentMonthExpense, 230000);
    expect(
      app.wallets.firstWhere((w) => w.name == demoBank.name).balance,
      -230000,
    );
  });
}
