import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuflow/src/components/providers/index.dart';
import 'package:sakuflow/src/data/index.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_firebase.dart';

const _email = 'uji@contoh.id';
const _password = 'rahasia123';

void main() {
  late FakeCloud cloud;
  late FakePhoneCloud phone;
  late String uid;

  Future<FakePhoneCloud> signedInPhone() async {
    final next = await cloud.newPhone();
    await next.auth.signInWithEmailAndPassword(
      email: _email,
      password: _password,
    );
    return next;
  }

  FinanceProvider openApp(FakePhoneCloud on) => FinanceProvider(
    repository: FinanceRepository(firestore: on.firestore, auth: on.auth),
  );

  Map<String, dynamic>? cloudDoc(String path) => cloud.docs['users/$uid/$path'];

  double cloudBalance(String walletId) =>
      (cloudDoc('wallets/$walletId')!['balance'] as num).toDouble();

  Future<void> spend(
    FinanceProvider app,
    double amount, {
    String note = '',
    String walletId = 'starter-bank',
  }) => app.addTransaction(
    walletId: walletId,
    title: 'Makan siang',
    categoryId: 'food',
    type: TransactionType.expense,
    amount: amount,
    note: note,
  );

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    cloud = FakeCloud();
    phone = await cloud.newPhone();
    final made = await phone.auth.createUserWithEmailAndPassword(
      email: _email,
      password: _password,
    );
    uid = made.user!.uid;
  });

  group('membuka aplikasi', () {
    test('akun baru mendapat tiga dompet kosong di cloud', () async {
      final app = openApp(phone);
      await app.initialize();
      expect(app.wallets.map((w) => w.balance), [0, 0, 0]);
      expect(cloud.pathsUnder('users/$uid/wallets'), hasLength(3));
    });

    test('server bermasalah tidak memunculkan data contoh', () async {
      final app = openApp(phone);
      await app.initialize();
      await app.updateWalletBalance('starter-bank', 500000);

      // HP baru: belum punya salinan apa pun, dan server sedang bermasalah.
      SharedPreferences.setMockInitialValues({});
      final fresh = openApp(await signedInPhone());
      cloud.rejects = (_, _) => true;
      await fresh.initialize();
      expect(fresh.transactions, isEmpty);
      expect(fresh.wallets.where((w) => w.name == 'BCA Utama'), isEmpty);
      expect(fresh.lastError, isNotNull);
    });

    test(
      'sinyal hilang di HP baru tidak mengosongkan saldo di cloud',
      () async {
        final app = openApp(phone);
        await app.initialize();
        await app.updateWalletBalance('starter-bank', 500000);

        SharedPreferences.setMockInitialValues({});
        final other = await signedInPhone();
        other.goOffline();
        final fresh = openApp(other);
        await fresh.initialize().timeout(
          const Duration(seconds: 1),
          onTimeout: () {},
        );
        await other.goOnline();
        expect(cloudBalance('starter-bank'), 500000);
      },
    );

    test('tanpa sinyal, catatan terakhir di HP ini tetap terbuka', () async {
      final app = openApp(phone);
      await app.initialize();
      await spend(app, 20000);
      phone.goOffline();
      final again = openApp(phone);
      await again.initialize();
      expect(again.transactions.single.amount, 20000);
    });
  });

  group('mencatat', () {
    test('catatan dan saldo sampai bersama-sama', () async {
      final app = openApp(phone);
      await app.initialize();
      await spend(app, 20000);
      expect(cloudBalance('starter-bank'), -20000);
      expect(cloud.pathsUnder('users/$uid/transactions'), hasLength(1));
    });

    test('tanpa sinyal, menyimpan tidak menunggu dan tidak hilang', () async {
      final app = openApp(phone);
      await app.initialize();
      phone.goOffline();
      await spend(app, 20000).timeout(const Duration(seconds: 6));
      expect(app.transactions.single.amount, 20000);

      // Aplikasi ditutup sebelum ada sinyal, lalu dibuka lagi.
      final again = openApp(phone);
      await again.initialize();
      expect(again.transactions.single.amount, 20000);

      await phone.goOnline();
      expect(cloudBalance('starter-bank'), -20000);
      expect(cloud.pathsUnder('users/$uid/transactions'), hasLength(1));
    });

    test('catatan yang ditolak server tidak mengubah saldo', () async {
      final app = openApp(phone);
      await app.initialize();
      cloud.rejects = (path, _) => path.contains('/transactions/');
      await expectLater(spend(app, 20000), throwsA(anything));
      expect(cloudBalance('starter-bank'), 0);
      expect(app.transactions, isEmpty);
      expect(app.walletsById['starter-bank']!.balance, 0);
    });

    test('dua HP dengan akun sama tidak saling menimpa saldo', () async {
      final first = openApp(phone);
      await first.initialize();
      final second = openApp(await signedInPhone());
      await second.initialize();

      await spend(first, 100000);
      // HP kedua belum memuat ulang, jadi masih melihat saldo lama.
      await spend(second, 50000);
      expect(cloudBalance('starter-bank'), -150000);
    });

    test('membekukan dompet dari HP lama tidak menimpa saldo', () async {
      final first = openApp(phone);
      await first.initialize();
      final second = openApp(await signedInPhone());
      await second.initialize();
      await spend(first, 100000);
      await second.toggleWalletFreeze('starter-bank');
      expect(cloudBalance('starter-bank'), -100000);
      expect(cloudDoc('wallets/starter-bank')!['isFrozen'], isTrue);
    });

    test('transfer menggeser dua dompet, dan batal kalau dihapus', () async {
      final app = openApp(phone);
      await app.initialize();
      final tx = await app.addTransaction(
        walletId: 'starter-bank',
        destinationWalletId: 'starter-cash',
        title: 'Tarik tunai',
        categoryId: 'other_expense',
        type: TransactionType.transfer,
        amount: 75000,
      );
      expect(cloudBalance('starter-bank'), -75000);
      expect(cloudBalance('starter-cash'), 75000);
      await app.deleteTransaction(tx.id);
      expect(cloudBalance('starter-bank'), 0);
      expect(cloudBalance('starter-cash'), 0);
      expect(cloud.pathsUnder('users/$uid/transactions'), isEmpty);
    });

    test('teks panjang dipotong sesuai batas aturan server', () async {
      final app = openApp(phone);
      await app.initialize();
      await app.addTransaction(
        walletId: 'starter-bank',
        title: 'T' * 300,
        merchant: 'M' * 300,
        categoryId: 'food',
        type: TransactionType.expense,
        amount: 1000,
        note: 'Dicatat lewat suara: ${'kata ' * 200}',
        receiptRawText: 'x' * 9000,
        receiptItems: [
          const ReceiptLineItem(name: '', quantity: 1, price: 1000),
          ReceiptLineItem(name: 'B' * 400, quantity: 1, price: 0),
        ],
      );
      final saved =
          cloud.docs[cloud.pathsUnder('users/$uid/transactions').single]!;
      expect((saved['title'] as String).length, 120);
      expect((saved['merchant'] as String).length, 120);
      expect((saved['note'] as String).length, 500);
      expect((saved['receiptRawText'] as String).length, 8000);
      for (final item in saved['receiptItems'] as List) {
        expect((item['name'] as String).length, inInclusiveRange(1, 160));
      }
    });
  });

  group('tabungan dan tagihan', () {
    test('setoran tabungan: catatan, saldo, dan target jadi satu', () async {
      final app = openApp(phone);
      await app.initialize();
      final goal = await app.addSavingsGoal(
        title: 'Dana Darurat',
        targetAmount: 1000000,
        colorHex: '#FFC546',
        iconKey: 'shield',
      );
      // Koneksi putus tepat setelah tulisan pertama sampai.
      var arrived = 0;
      cloud.rejects = (path, _) =>
          path.contains('/contributions/') && ++arrived > 0;
      await expectLater(
        app.contributeToSavingsGoal(
          goalId: goal.id,
          walletId: 'starter-bank',
          amount: 100000,
        ),
        throwsA(anything),
      );
      expect(cloudBalance('starter-bank'), 0);
      expect(cloudDoc('savings_goals/${goal.id}')!['currentAmount'], 0);
      expect(cloud.pathsUnder('users/$uid/transactions'), isEmpty);

      cloud.rejects = null;
      await app.contributeToSavingsGoal(
        goalId: goal.id,
        walletId: 'starter-bank',
        amount: 100000,
      );
      expect(cloudBalance('starter-bank'), -100000);
      expect(cloudDoc('savings_goals/${goal.id}')!['currentAmount'], 100000);
    });

    test('membayar tagihan melunasi dan mengurangi saldo bersamaan', () async {
      final app = openApp(phone);
      await app.initialize();
      final bill = await app.addBillDebt(
        kind: BillDebtKind.bill,
        title: 'Listrik',
        counterparty: 'PLN',
        amount: 250000,
        dueDate: DateTime(2026, 12, 30),
      );
      cloud.rejects = (path, next) =>
          path.contains('/bills_debts/') && next?['status'] == 'paid';
      await expectLater(
        app.settleBillDebt(id: bill.id, walletId: 'starter-bank'),
        throwsA(anything),
      );
      expect(cloudBalance('starter-bank'), 0);
      expect(app.billsDebts.single.status, SettlementStatus.pending);

      cloud.rejects = null;
      await app.settleBillDebt(id: bill.id, walletId: 'starter-bank');
      expect(cloudBalance('starter-bank'), -250000);
      expect(cloudDoc('bills_debts/${bill.id}')!['status'], 'paid');
    });

    test('menghapus target ikut menghapus riwayat setorannya', () async {
      final app = openApp(phone);
      await app.initialize();
      final goal = await app.addSavingsGoal(
        title: 'Liburan',
        targetAmount: 1000000,
        colorHex: '#FFC546',
        iconKey: 'beach',
      );
      await app.contributeToSavingsGoal(
        goalId: goal.id,
        walletId: 'starter-bank',
        amount: 100000,
      );
      await app.deleteSavingsGoal(goal.id);
      expect(cloud.pathsUnder('users/$uid/savings_goals'), isEmpty);
    });
  });

  test('satu dokumen rusak tidak menggagalkan seluruh catatan', () async {
    final app = openApp(phone);
    await app.initialize();
    await spend(app, 20000);
    cloud.docs['users/$uid/transactions/rusak'] = {
      'id': 'rusak',
      'walletId': 'starter-bank',
      'title': 'Struk',
      'categoryId': 'food',
      'type': 'expense',
      'amount': 1000,
      'occurredAt': Timestamp.now(),
      'receiptItems': [
        {'name': 5, 'quantity': 'dua', 'price': null},
      ],
    };
    final again = openApp(phone);
    await again.initialize();
    expect(again.transactions, hasLength(2));
    expect(again.lastError, isNull);
  });
}
