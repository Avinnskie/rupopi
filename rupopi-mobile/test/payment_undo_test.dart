import 'package:flutter_test/flutter_test.dart';
import 'package:sakuflow/src/components/providers/index.dart';
import 'package:sakuflow/src/data/index.dart';
import 'package:sakuflow/src/data/payment_link.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_firebase.dart';

/// Menghapus catatan pembayaran ikut mengembalikan yang dibayarnya.
void main() {
  late FakeCloud cloud;
  late FakePhoneCloud phone;
  late FinanceProvider app;
  late String uid;
  const wallet = 'starter-bank';

  FinanceProvider open() => FinanceProvider(
    repository: FinanceRepository(firestore: phone.firestore, auth: phone.auth),
  );

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    cloud = FakeCloud();
    phone = await cloud.newPhone();
    await phone.auth.createUserWithEmailAndPassword(
      email: 'uji@contoh.id',
      password: 'rahasia123',
    );
    uid = phone.auth.currentUser!.uid;
    // Sama seperti firestore.rules: status tagihan tidak bisa mundur.
    cloud.rejects = (path, next) {
      if (!path.contains('/bills_debts/') || next == null) return false;
      const order = ['pending', 'partial', 'paid'];
      final before = cloud.docs[path]?['status'];
      return before != null &&
          order.indexOf(next['status'] as String) <
              order.indexOf(before as String);
    };
    app = open();
    await app.initialize();
    await app.updateWalletBalance(wallet, 1000000);
  });

  double balance() => app.walletsById[wallet]!.balance;

  /// Yang tampil di layar harus sama dengan isi server.
  Future<void> expectSameAsServer() async {
    final fresh = open();
    await fresh.initialize();
    expect(fresh.walletsById[wallet]!.balance, balance());
    expect(
      fresh.billsDebts.map((b) => (b.id, b.paidAmount, b.status)),
      app.billsDebts.map((b) => (b.id, b.paidAmount, b.status)),
    );
    expect(
      fresh.savingsGoals.map((g) => (g.currentAmount, g.contributions.length)),
      app.savingsGoals.map((g) => (g.currentAmount, g.contributions.length)),
    );
    expect(
      fresh.entrustedFunds.map((f) => (f.releasedAmount, f.isSettled)),
      app.entrustedFunds.map((f) => (f.releasedAmount, f.isSettled)),
    );
    expect(fresh.transactions.length, app.transactions.length);
  }

  Future<BillDebtModel> addBill() => app.addBillDebt(
    kind: BillDebtKind.bill,
    title: 'Listrik',
    counterparty: 'PLN',
    amount: 300000,
    dueDate: DateTime(2026, 12, 30),
  );

  test('tagihan lunas kembali belum lunas', () async {
    final bill = await addBill();
    await app.settleBillDebt(id: bill.id, walletId: wallet);
    expect(app.billsDebts.single.status, SettlementStatus.paid);
    final payment = app.transactions.single;
    expect(app.effectOfDeleting(payment), contains('Listrik'));

    await app.deleteTransaction(payment.id);
    expect(balance(), 1000000);
    expect(app.billsDebts.single.status, SettlementStatus.pending);
    expect(app.billsDebts.single.paidAmount, 0);
    expect(cloud.pathsUnder('users/$uid/bills_debts'), hasLength(1));
    await expectSameAsServer();

    // Masih bisa dibayar lagi seperti biasa.
    await app.settleBillDebt(
      id: app.billsDebts.single.id,
      walletId: wallet,
    );
    expect(app.billsDebts.single.status, SettlementStatus.paid);
    await expectSameAsServer();
  });

  test('cicilan dihapus satu per satu, dari urutan mana pun', () async {
    final bill = await addBill();
    for (final amount in [100000.0, 50000.0, 150000.0]) {
      await app.settleBillDebt(
        id: bill.id,
        walletId: wallet,
        customAmount: amount,
      );
    }
    expect(app.billsDebts.single.status, SettlementStatus.paid);
    String paymentOf(double amount) =>
        app.transactions.firstWhere((t) => t.amount == amount).id;

    await app.deleteTransaction(paymentOf(50000));
    expect(app.billsDebts.single.status, SettlementStatus.partial);
    expect(app.billsDebts.single.paidAmount, 250000);
    await app.deleteTransaction(paymentOf(150000));
    expect(app.billsDebts.single.paidAmount, 100000);
    await app.deleteTransaction(paymentOf(100000));
    expect(app.billsDebts.single.status, SettlementStatus.pending);
    expect(balance(), 1000000);
    await expectSameAsServer();
  });

  test('pembayaran satu tagihan tidak menyentuh tagihan lain', () async {
    final first = await addBill();
    final second = await addBill();
    await app.settleBillDebt(id: first.id, walletId: wallet);
    await app.settleBillDebt(id: second.id, walletId: wallet);
    final payment = app.transactions.firstWhere(
      (t) => PaymentLink.isPaymentFor(first.id, t.id),
    );
    await app.deleteTransaction(payment.id);
    expect(
      app.billsDebts.where((b) => b.status == SettlementStatus.paid).single.id,
      second.id,
    );
  });

  test('piutang yang batal diterima kembali terbuka', () async {
    final item = await app.addBillDebt(
      kind: BillDebtKind.receivable,
      title: 'Patungan makan',
      counterparty: 'Raka',
      amount: 80000,
      dueDate: DateTime(2026, 12, 30),
    );
    await app.settleBillDebt(id: item.id, walletId: wallet);
    expect(balance(), 1080000);
    await app.deleteTransaction(app.transactions.single.id);
    expect(balance(), 1000000);
    expect(app.billsDebts.single.status, SettlementStatus.pending);
  });

  test('setoran tabungan ditarik kembali dari targetnya', () async {
    final goal = await app.addSavingsGoal(
      title: 'Liburan',
      targetAmount: 5000000,
      initialAmount: 200000,
      colorHex: '#FFC546',
      iconKey: 'flight',
    );
    for (final amount in [100000.0, 70000.0]) {
      await app.contributeToSavingsGoal(
        goalId: goal.id,
        walletId: wallet,
        amount: amount,
      );
    }
    final deposit = app.transactions.firstWhere((t) => t.amount == 100000);
    expect(app.effectOfDeleting(deposit), contains('Liburan'));
    await app.deleteTransaction(deposit.id);
    expect(app.savingsGoals.single.currentAmount, 270000);
    expect(app.savingsGoals.single.contributions.single.amount, 70000);
    expect(balance(), 930000);
    await expectSameAsServer();
  });

  test('setoran dari versi lama, yang ID-nya berbeda, tetap dikenali', () {
    final now = DateTime(2026, 12, 20, 9);
    SavingsContribution deposit(String id, DateTime at) => SavingsContribution(
      id: id,
      goalId: 'g',
      walletId: 'w',
      amount: 50000,
      contributedAt: at,
    );
    final goal = SavingsGoalModel(
      id: 'g',
      title: 'Laptop',
      targetAmount: 1000000,
      currentAmount: 100000,
      colorHex: '#FFC546',
      iconKey: 'laptop',
      contributions: [
        deposit('lain', now.subtract(const Duration(days: 7))),
        deposit('ini', now),
      ],
    );
    TransactionModel tx(TransactionType type) => TransactionModel(
      id: 'catatan',
      walletId: 'w',
      title: 'Tabungan: Laptop',
      categoryId: 'savings_out',
      type: type,
      amount: 50000,
      occurredAt: now.add(const Duration(milliseconds: 40)),
    );
    expect(PaymentLink.depositOf(goal, tx(TransactionType.savings))!.id, 'ini');
    expect(PaymentLink.depositOf(goal, tx(TransactionType.expense)), isNull);
  });

  test('titipan: pencairan dibatalkan, lalu uang masuknya dihapus', () async {
    final fund = await app.addEntrustedFund(
      walletId: wallet,
      title: 'Kas kelas',
      ownerName: 'Dina',
      purpose: EntrustedPurpose.groupCash,
      amount: 400000,
    );
    await app.releaseEntrustedFund(id: fund.id);
    expect(app.entrustedFunds.single.isSettled, isTrue);
    final release = app.transactions.firstWhere(
      (t) => t.type == TransactionType.expense,
    );
    await app.deleteTransaction(release.id);
    expect(app.entrustedFunds.single.isSettled, isFalse);
    expect(app.entrustedFunds.single.remainingAmount, 400000);
    expect(balance(), 1400000);
    await expectSameAsServer();

    await app.deleteTransaction(app.transactions.single.id);
    expect(app.entrustedFunds, isEmpty);
    expect(balance(), 1000000);
    await expectSameAsServer();
  });

  test('kalau server menolak, tidak ada yang berubah sebagian', () async {
    final bill = await addBill();
    await app.settleBillDebt(id: bill.id, walletId: wallet);
    cloud.rejects = (path, next) => path.contains('/bills_debts/');
    await expectLater(
      app.deleteTransaction(app.transactions.single.id),
      throwsA(isA<SaveFailure>()),
    );
    expect(app.billsDebts.single.status, SettlementStatus.paid);
    expect(app.transactions, hasLength(1));
    expect(balance(), 700000);
    await expectSameAsServer();
  });

  test('catatan biasa tidak punya akibat lain', () async {
    final tx = await app.addTransaction(
      walletId: wallet,
      title: 'Kopi',
      categoryId: 'food',
      type: TransactionType.expense,
      amount: 18000,
    );
    expect(app.effectOfDeleting(tx), isNull);
  });
}
