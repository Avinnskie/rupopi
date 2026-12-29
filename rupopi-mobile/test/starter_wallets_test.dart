import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuflow/src/components/molecules/digital_wallet_card.dart';
import 'package:sakuflow/src/components/providers/index.dart';
import 'package:sakuflow/src/data/index.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_firebase.dart';

/// Dompet bawaan hanya cadangan untuk yang belum memilih dompetnya sendiri.
void main() {
  late FakeCloud cloud;
  late FakePhoneCloud phone;
  late String uid;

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

  Future<void> addBca(FinanceProvider app) => app.addWallet(
    name: 'BCA',
    type: WalletType.bank,
    accountSuffix: '',
    initialBalance: 500000,
    theme: WalletCardTheme.blue,
  );

  List<String> names(FinanceProvider app) => [
    for (final w in app.wallets) w.name,
  ];

  test('hilang setelah ada dompet sendiri, juga saat dibuka lagi', () async {
    final app = await openApp();
    expect(app.wallets, hasLength(3));

    await addBca(app);
    expect(names(app), ['BCA']);
    expect(app.unfilledWallets, isEmpty);
    expect(app.totalBalance, 500000);

    expect(names(await openApp()), ['BCA']);
    // Hanya tidak ditampilkan. Tidak ada yang dihapus dari akunnya.
    expect(cloud.pathsUnder('users/$uid/wallets'), hasLength(4));
  });

  test('yang sudah diisi atau pernah dipakai tetap ada', () async {
    final app = await openApp();
    await app.updateWalletBalance('starter-bank', 0);
    await app.addTransaction(
      walletId: 'starter-cash',
      title: 'Parkir',
      categoryId: 'transport',
      type: TransactionType.expense,
      amount: 2000,
    );
    await addBca(app);
    expect(names(app), ['Rekening Utama', 'Dompet Tunai', 'BCA']);
    expect(names(await openApp()), ['Rekening Utama', 'Dompet Tunai', 'BCA']);
  });

  testWidgets('menyembunyikan saldo tidak meregangkan hurufnya', (
    tester,
  ) async {
    Future<Text> label(double balance, {required bool isKnown}) async {
      final wallet = WalletModel(
        id: 'a',
        name: 'BCA',
        type: WalletType.bank,
        accountSuffix: WalletModel.noSuffix,
        balance: balance,
        isBalanceKnown: isKnown,
        theme: WalletCardTheme.blue,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: SakuTheme.buildTheme(),
          home: Scaffold(
            body: DigitalWalletCard(
              wallet: wallet,
              isBalanceHidden: true,
              onToggleBalanceVisibility: () {},
              onToggleFreeze: () {},
              onToggleActive: (_) {},
              onTransferTap: () {},
              onDetailsTap: () {},
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      return tester.widget<Text>(
        find.text(
          isKnown ? SakuFormatters.hiddenRupiah : WalletModel.unfilledLabel,
        ),
      );
    }

    expect((await label(500000, isKnown: true)).style!.letterSpacing, -0.9);
    expect((await label(0, isKnown: false)).style!.letterSpacing, -0.9);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
