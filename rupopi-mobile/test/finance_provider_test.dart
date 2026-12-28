import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/components/atoms/index.dart';
import 'package:sakuflow/src/components/organisms/index.dart';
import 'package:sakuflow/src/components/providers/index.dart';
import 'package:sakuflow/src/data/index.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_firebase.dart';

/// Hitungan uang di [FinanceProvider], dari dompet kosong dengan akun tiruan.
void main() {
  late FakePhoneCloud phone;
  late FinanceProvider app;
  late String wallet;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    phone = await FakeCloud().newPhone();
    await phone.auth.createUserWithEmailAndPassword(
      email: 'uji@contoh.id',
      password: 'rahasia123',
    );
    app = FinanceProvider(
      repository: FinanceRepository(
        firestore: phone.firestore,
        auth: phone.auth,
      ),
    );
    await app.initialize();
    wallet = app.wallets.first.id;
    await app.updateWalletBalance(wallet, 1000000);
  });

  double balance([String? id]) => app.walletsById[id ?? wallet]!.balance;

  Future<void> record(
    TransactionType type,
    double amount, {
    String category = 'food',
    double discount = 0,
    bool isEntrusted = false,
    DateTime? at,
  }) => app.addTransaction(
    walletId: wallet,
    title: '',
    categoryId: category,
    type: type,
    amount: amount,
    discountAmount: discount,
    isEntrusted: isEntrusted,
    occurredAt: at,
  );

  test('pemasukan dan pengeluaran bulan ini, bulan lalu tidak ikut', () async {
    final now = DateTime.now();
    await record(TransactionType.income, 500000, category: 'salary');
    await record(TransactionType.expense, 200000);
    await record(
      TransactionType.expense,
      50000,
      at: DateTime(now.year, now.month - 1, 15),
    );
    expect(app.currentMonthIncome, 500000);
    expect(app.currentMonthExpense, 200000);
    expect(app.totalAllTimeExpense, 250000);
    expect(balance(), 1250000);
    expect(app.monthlySavingsRate, 60);
  });

  test('voucher dihitung sebagai hemat, tidak mengurangi saldo lagi', () async {
    await record(TransactionType.expense, 80000, discount: 20000);
    expect(app.currentMonthVoucherSavings, 20000);
    expect(app.currentMonthVoucherCount, 1);
    expect(app.currentMonthExpense, 80000);
    expect(balance(), 920000);
  });

  test('potongan negatif dianggap tidak ada', () async {
    await record(TransactionType.expense, 80000, discount: -5000);
    expect(app.transactions.single.discountAmount, 0);
    expect(app.currentMonthVoucherCount, 0);
  });

  test('budget berubah dari aman, hampir habis, sampai lewat', () async {
    await app.upsertBudget(categoryId: 'food', limitAmount: 100000);
    BudgetHealth health() => app.currentMonthBudgets.single.evaluateHealth(
      app.currentMonthSpendByCategory['food'] ?? 0,
    );
    await record(TransactionType.expense, 50000);
    expect(health(), BudgetHealth.safe);
    await record(TransactionType.expense, 35000);
    expect(health(), BudgetHealth.warning);
    await record(TransactionType.expense, 20000);
    expect(health(), BudgetHealth.exceeded);
    expect(app.activeAlerts.single.isCritical, isTrue);

    // Mengubah batas kategori yang sama tidak membuat budget kedua.
    await app.upsertBudget(categoryId: 'food', limitAmount: 500000);
    expect(app.currentMonthBudgets, hasLength(1));
    expect(health(), BudgetHealth.safe);
  });

  test('hutang dicicil, lalu tidak bisa dibayar lebih dari sisanya', () async {
    final debt = await app.addBillDebt(
      kind: BillDebtKind.debt,
      title: 'Pinjam teman',
      counterparty: 'Budi',
      amount: 300000,
      dueDate: DateTime.now().add(const Duration(days: 20)),
    );
    await app.settleBillDebt(
      id: debt.id,
      walletId: wallet,
      customAmount: 100000,
    );
    expect(app.billsDebts.single.status, SettlementStatus.partial);
    expect(app.totalUnpaidDebts, 200000);

    await app.settleBillDebt(
      id: debt.id,
      walletId: wallet,
      customAmount: 999999,
    );
    expect(app.billsDebts.single.status, SettlementStatus.paid);
    expect(app.totalUnpaidDebts, 0);
    expect(balance(), 700000);

    // Sudah lunas, jadi pembayaran berikutnya tidak tercatat.
    await app.settleBillDebt(id: debt.id, walletId: wallet);
    expect(app.transactions, hasLength(2));
  });

  test('piutang yang dibayar menambah saldo', () async {
    final owed = await app.addBillDebt(
      kind: BillDebtKind.receivable,
      title: 'Patungan',
      counterparty: 'Sari',
      amount: 150000,
      dueDate: DateTime.now(),
    );
    await app.settleBillDebt(id: owed.id, walletId: wallet);
    expect(balance(), 1150000);
  });

  test('uang titipan masuk saldo, tetapi bukan uang sendiri', () async {
    final fund = await app.addEntrustedFund(
      walletId: wallet,
      title: 'Kas RT',
      ownerName: 'Warga',
      purpose: EntrustedPurpose.groupCash,
      amount: 400000,
    );
    expect(balance(), 1400000);
    expect(app.personalBalanceForWallet(wallet), 1000000);
    expect(app.currentMonthIncome, 0);

    await app.releaseEntrustedFund(id: fund.id, customAmount: 150000);
    expect(app.totalEntrustedHeld, 250000);
    await app.releaseEntrustedFund(id: fund.id);
    expect(app.entrustedFunds.single.isSettled, isTrue);
    expect(balance(), 1000000);
    expect(app.currentMonthExpense, 0);
  });

  test('banyak catatan sekaligus tetap terhitung semua', () async {
    await Future.wait([
      for (var i = 0; i < 25; i++) record(TransactionType.expense, 1000),
    ]);
    expect(app.transactions, hasLength(25));
    expect(balance(), 975000);
  });

  test('isian nominal yang aneh menjadi nol, bukan angka ngawur', () {
    expect(SakuFormatters.parseRupiahInput(''), 0);
    expect(SakuFormatters.parseRupiahInput('abc'), 0);
    expect(SakuFormatters.parseRupiahInput('-5000'), 5000);
    expect(
      SakuFormatters.parseRupiahInput('-5000', allowNegative: true),
      -5000,
    );
    expect(SakuFormatters.parseRupiahInput('Rp 1.250.000'), 1250000);
  });

  testWidgets('tombol simpan yang ditekan dua kali hanya menyimpan sekali', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: app,
        child: MaterialApp(
          navigatorKey: navigator,
          home: const Text('Halaman sebelumnya'),
        ),
      ),
    );
    navigator.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => const WalletFormPage()),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(1), 'Dompet Baru');
    final save = find.widgetWithText(PillButton, 'Simpan Dompet');
    final before = app.wallets.length;
    // Tanpa sinyal, menyimpan butuh beberapa detik.
    phone.goOffline();
    await tester.tap(save);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(save);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(app.wallets, hasLength(before + 1));
    expect(find.text('Halaman sebelumnya'), findsOneWidget);
  });
}
