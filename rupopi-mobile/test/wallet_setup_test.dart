import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/app/app_entry_gate.dart';
import 'package:sakuflow/src/app/onboarding_page.dart';
import 'package:sakuflow/src/components/organisms/index.dart';
import 'package:sakuflow/src/components/providers/index.dart';
import 'package:sakuflow/src/data/index.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/balance_screenshot_parser.dart';
import 'package:sakuflow/src/lib/firebase_config.dart';
import 'package:sakuflow/src/lib/product_analytics.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_firebase.dart';

const _email = 'uji@contoh.id';
const _password = 'rahasia123';

void main() {
  late FakeCloud cloud;
  late FakePhoneCloud phone;

  Map<String, Map<String, dynamic>> cloudWallets() => {
    for (final e in cloud.docs.entries)
      if (e.key.contains('/wallets/')) e.key.split('/').last: e.value,
  };

  FinanceProvider openApp(FakePhoneCloud on) => FinanceProvider(
    repository: FinanceRepository(firestore: on.firestore, auth: on.auth),
  );

  Future<WalletSetupController> newSetup([String key = 'uji']) =>
      WalletSetupController.resume(
        WalletSetupStore.onboarding(key),
        source: WalletSetupSource.onboarding,
      );

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    cloud = FakeCloud();
    phone = await cloud.newPhone();
  });

  group('menyimpan beberapa dompet', () {
    late FinanceProvider app;
    late WalletSetupController setup;

    setUp(() async {
      await phone.auth.createUserWithEmailAndPassword(
        email: _email,
        password: _password,
      );
      app = openApp(phone);
      await app.initialize(withStarters: false);
      setup = await newSetup();
      setup
        ..add(WalletPreset.bca)
        ..add(WalletPreset.bca)
        ..add(WalletPreset.gopay)
        ..add(WalletPreset.cash);
      final [bca, bca2, _, cash] = setup.draft.wallets;
      setup
        ..setBalance(bca.id, 2500000)
        ..setBalance(bca2.id, 0)
        ..setBalance(cash.id, 150000);
    });

    test('akun baru tidak diberi dompet yang tidak dipilih', () {
      expect(app.wallets, isEmpty);
      expect(cloudWallets(), isEmpty);
    });

    test('semuanya jadi sekaligus, dua rekening BCA tetap terpisah', () async {
      await app.createWallets(setup.wallets);
      expect(app.wallets.map((w) => w.name), [
        'BCA',
        'BCA 2',
        'GoPay',
        'Uang tunai',
      ]);
      expect(app.wallets.map((w) => w.id).toSet(), hasLength(4));
      expect(app.wallets.map((w) => w.sortOrder), [0, 1, 2, 3]);
      expect(cloudWallets(), hasLength(4));
      expect(app.totalBalance, 2650000);
    });

    test(
      'saldo nol berbeda dengan yang belum diisi, juga di HP lain',
      () async {
        await app.createWallets(setup.wallets);
        SharedPreferences.setMockInitialValues({});
        final other = await cloud.newPhone();
        await other.auth.signInWithEmailAndPassword(
          email: _email,
          password: _password,
        );
        final elsewhere = openApp(other);
        await elsewhere.initialize();

        for (final phone in [app, elsewhere]) {
          final byName = {for (final w in phone.wallets) w.name: w};
          expect(byName['BCA 2']!.isBalanceKnown, isTrue);
          expect(byName['BCA 2']!.balanceLabel, 'Rp 0');
          expect(byName['GoPay']!.isBalanceKnown, isFalse);
          expect(byName['GoPay']!.balanceLabel, 'Belum diisi');
          expect(phone.unfilledWallets.map((w) => w.name), ['GoPay']);
        }
      },
    );

    test(
      'perbedaannya tetap ada setelah aplikasi dibuka tanpa sinyal',
      () async {
        await app.createWallets(setup.wallets);
        phone.goOffline();
        final again = openApp(phone);
        await again.initialize();
        expect(again.unfilledWallets.map((w) => w.name), ['GoPay']);
        expect(again.totalBalance, 2650000);
      },
    );

    test('saldo awal bukan pemasukan', () async {
      await app.createWallets(setup.wallets);
      await app.setWalletBalances({app.wallets[2].id: 90000});
      await app.updateWalletBalance(app.wallets[0].id, 3000000);
      expect(app.transactions, isEmpty);
      expect(app.currentMonthIncome, 0);
      expect(app.currentMonthExpense, 0);
      expect(
        cloud.docs.keys.where((k) => k.contains('/transactions/')),
        isEmpty,
      );
    });

    test('ditekan berulang kali tetap empat dompet', () async {
      await Future.wait([
        for (var i = 0; i < 5; i++) app.createWallets(setup.wallets),
      ]);
      await app.createWallets(setup.wallets);
      expect(app.wallets, hasLength(4));
      expect(cloudWallets(), hasLength(4));
    });

    test('ditutup setelah tersimpan, lalu diulang: tidak dobel', () async {
      await app.createWallets(setup.wallets);
      // Aplikasi mati sebelum sempat menandai selesai.
      await Future<void>.delayed(Duration.zero);
      final again = openApp(phone);
      await again.initialize(withStarters: false);
      await again.createWallets((await newSetup()).wallets);
      expect(again.wallets, hasLength(4));
      expect(cloudWallets(), hasLength(4));
    });

    test('tanpa sinyal tidak menunggu, lalu menyusul utuh', () async {
      phone.goOffline();
      await app
          .createWallets(setup.wallets)
          .timeout(const Duration(seconds: 6));
      expect(app.wallets, hasLength(4));
      expect(cloudWallets(), isEmpty);

      await phone.goOnline();
      final sent = cloudWallets().values;
      expect(sent, hasLength(4));
      expect(
        sent.map((w) => w['balance']),
        unorderedEquals([2500000, 0, 0, 150000]),
      );
    });

    test(
      'ditolak server: tidak ada yang jadi sebagian, lalu bisa diulang',
      () async {
        final third = setup.draft.wallets[2].id;
        cloud.rejects = (path, _) => path.endsWith(third);
        await expectLater(
          app.createWallets(setup.wallets),
          throwsA(isA<SaveFailure>()),
        );
        expect(app.wallets, isEmpty);
        expect(cloudWallets(), isEmpty);

        cloud.rejects = null;
        await app.createWallets(setup.wallets);
        expect(cloudWallets(), hasLength(4));
        expect(app.totalBalance, 2650000);
      },
    );

    test('dompet yang sudah ada tidak berubah sama sekali', () async {
      await app.createWallets(setup.wallets.take(2).toList());
      await app.addTransaction(
        walletId: app.wallets.first.id,
        title: 'Makan siang',
        categoryId: 'food',
        type: TransactionType.expense,
        amount: 25000,
      );
      final before = {
        for (final e in cloudWallets().entries) e.key: {...e.value},
      };

      final more = await newSetup('tambah');
      more
        ..add(WalletPreset.bca)
        ..add(WalletPreset.dana);
      // Termasuk kiriman lama yang datang lagi dengan saldo lamanya.
      await app.createWallets([...setup.wallets.take(2), ...more.wallets]);

      final after = cloudWallets();
      expect(after, hasLength(4));
      for (final id in before.keys) {
        expect(after[id], before[id]);
      }
      expect(app.wallets.map((w) => w.sortOrder), [0, 1, 2, 3]);
    });

    test(
      'catatan di dompet yang belum diisi tidak membuat saldo palsu',
      () async {
        await app.createWallets(setup.wallets);
        final gopay = app.wallets[2].id;
        await app.addTransaction(
          walletId: gopay,
          title: 'Kopi',
          categoryId: 'food',
          type: TransactionType.expense,
          amount: 20000,
        );
        expect(app.walletsById[gopay]!.balanceLabel, 'Belum diisi');
        expect(app.totalBalance, 2650000);

        // Yang diketik adalah isi sekarang, jadi tidak dikurangi lagi.
        await app.setWalletBalances({gopay: 80000});
        expect(app.walletsById[gopay]!.balance, 80000);
        expect(app.totalBalance, 2730000);
        expect(app.unfilledWallets, isEmpty);
      },
    );

    test('sisa aman menandai saldo yang belum lengkap', () async {
      expect(app.safeToSpendSummary.isIncomplete, isFalse);
      await app.createWallets(setup.wallets);
      final partial = app.safeToSpendSummary;
      expect(partial.isIncomplete, isTrue);
      expect(partial.hasNoBalance, isFalse);
      expect(partial.unfilledWallets, 1);
      expect(partial.safeToSpend, 2650000);

      await app.setWalletBalances({app.unfilledWallets.single.id: 0});
      expect(app.safeToSpendSummary.isIncomplete, isFalse);
    });

    test(
      'dompet bawaan untuk yang melewati juga berstatus belum diisi',
      () async {
        await app.initialize();
        expect(app.wallets, hasLength(3));
        expect(app.unfilledWallets, hasLength(3));
        expect(app.safeToSpendSummary.hasNoBalance, isTrue);
        expect(app.wallets.any((w) => w.hasSuffix), isFalse);
      },
    );
  });

  group('isian yang belum selesai', () {
    test('dilanjutkan setelah aplikasi ditutup', () async {
      final setup = await newSetup();
      setup
        ..add(WalletPreset.mandiri)
        ..add(WalletPreset.ovo)
        ..setPayday(25)
        ..toggleGoal('budget_control');
      setup
        ..setBalance(setup.draft.wallets.first.id, 0)
        ..rename(setup.draft.wallets.last, 'OVO Kerja')
        ..goTo(WalletSetupStep.balances);
      await Future<void>.delayed(Duration.zero);

      final draft = (await newSetup()).draft;
      expect(draft.wallets.map((w) => w.name), ['Mandiri', 'OVO Kerja']);
      expect(draft.wallets.map((w) => w.balance), [0, null]);
      expect(draft.wallets.first.id, setup.draft.wallets.first.id);
      expect(draft.step, WalletSetupStep.balances.index);
      expect(draft.payday, 25);
      expect(draft.goals, {'budget_control'});
      expect(draft.startedAt, setup.draft.startedAt);
    });

    test('isian yang rusak dianggap belum ada', () async {
      for (final broken in [
        '',
        '{',
        '[]',
        '{"wallets":1}',
        '{"startedAt":0}',
      ]) {
        SharedPreferences.setMockInitialValues({
          'rupopi_wallet_setup_v1_uji': broken,
        });
        expect((await newSetup()).draft.wallets, isEmpty, reason: broken);
      }
    });

    test('salah sentuh: pilihan yang dikembalikan membawa saldonya', () async {
      final setup = await newSetup();
      setup.add(WalletPreset.bri);
      final wallet = setup.draft.wallets.single;
      setup.setBalance(wallet.id, 700000);
      setup.remove(setup.draft.wallets.single);
      expect(setup.draft.wallets, isEmpty);
      setup.add(WalletPreset.bri);
      expect(setup.draft.wallets.single.balance, 700000);
      expect(setup.draft.wallets.single.id, wallet.id);
    });

    test('nama bawaan menghindari nama yang sudah ada di akun', () async {
      final setup = await WalletSetupController.resume(
        WalletSetupStore.addMore('uji'),
        source: WalletSetupSource.addMore,
        takenNames: ['bca', 'BCA 2'],
      );
      setup
        ..add(WalletPreset.bca)
        ..add(WalletPreset.bca);
      expect(setup.draft.wallets.map((w) => w.name), ['BCA 3', 'BCA 4']);
    });

    test('jumlahnya dibatasi', () async {
      final setup = await newSetup();
      for (var i = 0; i < WalletSetupDraft.maxWallets; i++) {
        expect(setup.add(WalletPreset.custom, name: 'Pos $i'), isTrue);
      }
      expect(setup.add(WalletPreset.bca), isFalse);
      expect(setup.draft.wallets, hasLength(WalletSetupDraft.maxWallets));
    });

    test(
      'milik akun lain tidak terbawa, dan hilang saat dibersihkan',
      () async {
        final mine = await newSetup('aku');
        mine.add(WalletPreset.bca);
        final more = await WalletSetupController.resume(
          WalletSetupStore.addMore('aku'),
          source: WalletSetupSource.addMore,
        );
        more.add(WalletPreset.bni);
        await Future<void>.delayed(Duration.zero);
        expect((await newSetup('dia')).draft.wallets, isEmpty);

        await WalletSetupStore.clearAll('aku');
        expect((await newSetup('aku')).draft.wallets, isEmpty);
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getKeys().where((k) => k.contains('setup')), isEmpty);
      },
    );
  });

  group('data riset', () {
    tearDown(
      () => ProductAnalytics.instance
        ..sink = null
        ..hasConsent = false,
    );

    test('tidak keluar sebelum penggunanya setuju', () async {
      final events = <ProductEvent>[];
      ProductAnalytics.instance.sink = events.add;
      final setup = await newSetup();
      await setup.finish();
      expect(events, isEmpty);
    });

    test('layanan yang bermasalah tidak mengganggu pengaturan', () async {
      ProductAnalytics.instance
        ..hasConsent = true
        ..sink = (_) => throw StateError('mati');
      final setup = await newSetup();
      setup.add(WalletPreset.bca);
      await setup.finish();
    });
  });

  group('onboarding', () {
    late AuthProvider auth;
    late FinanceProvider finance;
    final events = <ProductEvent>[];

    /// Membuka aplikasi seperti dari awal, dengan isi HP yang sama.
    Future<void> launch(
      WidgetTester tester, {
      Size size = const Size(320, 568),
      bool isNewAccount = true,
      String name = 'Sari Dewi',
      Future<List<BalanceReading>> Function()? readScreenshots,
    }) async {
      tester.view.physicalSize = size * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      FirebaseBootstrap.replaceForTesting(phone.auth, phone.firestore);
      auth = AuthProvider();
      if (isNewAccount) {
        await tester.runAsync(
          () => auth.signUpWithEmail(
            fullName: name,
            email: _email,
            password: _password,
          ),
        );
      }
      finance = FinanceProvider();
      await tester.pumpWidget(
        MultiProvider(
          key: UniqueKey(),
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider<FinanceProvider>.value(value: finance),
            ChangeNotifierProvider(create: (_) => SharedWalletProvider()),
            ChangeNotifierProvider(create: (_) => NotificationProvider()),
            ChangeNotifierProvider(create: (_) => AppLockProvider()..load()),
          ],
          child: MaterialApp(
            theme: SakuTheme.buildTheme(),
            home: readScreenshots == null
                ? const AppEntryGate()
                : OnboardingPage(readScreenshots: readScreenshots),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(milliseconds: 400));
    }

    Future<void> tap(WidgetTester tester, Finder what) async {
      await tester.ensureVisible(what);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(what);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    /// Beranda diuji di layar biasa: huruf tes jauh lebih lebar daripada huruf
    /// aslinya, jadi di 320 piksel tombolnya tidak muat.
    void useWideScreen(WidgetTester tester) =>
        tester.view.physicalSize = const Size(430, 932) * 3;

    Future<void> fill(WidgetTester tester, int row, String amount) async {
      final field = find.byType(TextField).at(row);
      await tester.ensureVisible(field);
      await tester.enterText(field, amount);
      await tester.pump(const Duration(milliseconds: 100));
    }

    setUp(() {
      events.clear();
      ProductAnalytics.instance
        ..sink = events.add
        ..hasConsent = true;
    });
    tearDown(() {
      ProductAnalytics.instance
        ..sink = null
        ..hasConsent = false;
      FirebaseBootstrap.replaceForTesting(null, null);
    });

    testWidgets('dari pilih dompet sampai Beranda di layar kecil', (
      tester,
    ) async {
      await launch(tester);
      expect(find.text('Uangmu ada di mana saja?'), findsOneWidget);
      expect(find.textContaining('tidak tersambung ke bank'), findsOneWidget);

      await tap(tester, find.text('BCA'));
      await tap(tester, find.bySemanticsLabel('Tambah BCA satu lagi'));
      expect(find.text('BCA (2)'), findsOneWidget);
      await tap(tester, find.text('GoPay'));
      await tap(tester, find.text('Dompet lain'));
      await tester.enterText(find.byType(TextField), 'Celengan Rahasia');
      await tap(tester, find.text('Simpan Nama'));
      await tap(tester, find.text('Lanjut (4 dompet)'));

      expect(find.text('0 dari 4 dompet'), findsOneWidget);
      await fill(tester, 0, '7654321');
      await fill(tester, 1, '0');
      expect(find.text('2 dari 4 dompet'), findsOneWidget);
      expect(find.text('Rp 7.654.321'), findsOneWidget);
      await tap(tester, find.text('Lanjut'));

      await tap(tester, find.text('Tgl 25'));
      await tap(tester, find.text('Kelola banyak dompet'));
      useWideScreen(tester);
      await tester.pump();
      final done = find.text('Mulai Pakai Rupopi');
      await tester.tap(done);
      await tester.tap(done, warnIfMissed: false);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('Halo, Sari!'), findsOneWidget);
      expect(find.text('2 saldo belum diisi'), findsWidgets);
      expect(cloudWallets(), hasLength(4));
      expect(finance.totalBalance, 7654321);
      expect(finance.currentMonthIncome, 0);
      expect(auth.profile!.allowanceCycleDay, 25);
      expect(auth.profile!.usageGoals, ['multi_wallet']);
      final prefs = (await tester.runAsync(SharedPreferences.getInstance))!;
      expect(
        prefs.getKeys(),
        isNot(contains('rupopi_wallet_setup_v1_${auth.user!.uid}')),
      );

      final walletEvents = events
          .where((e) => e.name.startsWith('wallet_'))
          .toList();
      expect(walletEvents.map((e) => e.name), [
        'wallet_setup_started',
        'wallet_selection_completed',
        'wallet_balance_setup_completed',
        'wallet_setup_completed',
      ]);
      expect(walletEvents.last.params, {
        'source': 'onboarding',
        'wallet_count': 4,
        'filled_count': 2,
        'duration_bucket': 'under_30s',
      });
      // Hanya jumlah dan pilihan tetap. Nama dan nominalnya tidak ikut.
      const allowed = {
        'source',
        'wallet_count',
        'filled_count',
        'duration_bucket',
      };
      expect(events.expand((e) => e.params.keys).toSet(), allowed);
      final sent = events.join(' ');
      for (final secret in [
        '7654321',
        '7.654.321',
        'Celengan',
        'BCA',
        'Sari',
      ]) {
        expect(sent, isNot(contains(secret)));
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('tombol lanjut dan isian tetap terlihat di atas papan ketik', (
      tester,
    ) async {
      await launch(tester);
      for (final name in ['BCA', 'BRI', 'BNI', 'Mandiri']) {
        await tap(tester, find.text(name));
      }
      await tap(tester, find.text('Lanjut (4 dompet)'));
      tester.view.viewInsets = const FakeViewPadding(bottom: 230 * 3);
      await tester.showKeyboard(find.byType(TextField).last);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.enterText(find.byType(TextField).last, '125000');
      await tester.pump(const Duration(milliseconds: 600));

      const keyboardTop = 568 - 230;
      final next = tester.getRect(find.text('Lanjut'));
      expect(next.bottom, lessThanOrEqualTo(keyboardTop));
      final field = tester.getRect(find.byType(TextField).last);
      final total = tester.getRect(find.text('Total yang sudah diisi'));
      expect(field.bottom, lessThanOrEqualTo(total.top));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('ditutup di tengah jalan, lalu dilanjutkan', (tester) async {
      await launch(tester);
      await tap(tester, find.text('BCA'));
      await tap(tester, find.text('Lanjut (1 dompet)'));
      await fill(tester, 0, '300000');
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));

      await launch(tester, isNewAccount: false);
      expect(find.text('Isinya berapa sekarang?'), findsOneWidget);
      expect(find.text('300.000'), findsOneWidget);
      expect(cloudWallets(), isEmpty);
      // Kembali untuk mengubah pilihan, saldonya tidak hilang.
      await tap(tester, find.bySemanticsLabel('Kembali'));
      await tap(tester, find.text('DANA'));
      await tap(tester, find.text('Lanjut (2 dompet)'));
      expect(find.text('300.000'), findsOneWidget);
      expect(
        events.where((e) => e.name == 'wallet_setup_started'),
        hasLength(1),
      );
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('gagal menyimpan: isian tetap ada dan bisa dicoba lagi', (
      tester,
    ) async {
      await launch(tester);
      await tap(tester, find.text('BCA'));
      await tap(tester, find.text('GoPay'));
      await tap(tester, find.text('Lanjut (2 dompet)'));
      await fill(tester, 0, '300000');
      await tap(tester, find.text('Lanjut'));

      cloud.rejects = (path, _) => path.contains('/wallets/');
      await tap(tester, find.text('Mulai Pakai Rupopi'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Belum tersimpan'), findsOneWidget);
      expect(cloudWallets(), isEmpty);
      expect(auth.needsOnboarding, isTrue);
      await tester.pump(const Duration(seconds: 5));

      cloud.rejects = null;
      useWideScreen(tester);
      await tap(tester, find.text('Mulai Pakai Rupopi'));
      await tester.pump(const Duration(seconds: 1));
      expect(auth.needsOnboarding, isFalse);
      expect(cloudWallets(), hasLength(2));
      expect(finance.totalBalance, 300000);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets(
      'dompet jadi tetapi aplikasi mati: hanya langkah akhir yang diulang',
      (tester) async {
        await launch(tester);
        await tap(tester, find.text('BCA'));
        await tap(tester, find.text('Lanjut (1 dompet)'));
        await fill(tester, 0, '300000');
        final uid = auth.user!.uid;
        await tester.runAsync(
          () async => finance.createWallets((await newSetup(uid)).wallets),
        );
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));

        await launch(tester, isNewAccount: false);
        expect(find.text('Terakhir, biar pas'), findsOneWidget);
        expect(find.bySemanticsLabel('Kembali'), findsNothing);
        useWideScreen(tester);
        await tap(tester, find.text('Mulai Pakai Rupopi'));
        await tester.pump(const Duration(seconds: 1));
        expect(auth.needsOnboarding, isFalse);
        expect(cloudWallets(), hasLength(1));
        expect(finance.totalBalance, 300000);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 5));
      },
    );

    testWidgets('nama hanya ditanyakan kalau akunnya belum punya', (
      tester,
    ) async {
      await launch(tester, name: 'uji');
      await tap(tester, find.text('Lewati'));
      await tester.enterText(find.byType(TextField), 'S');
      await tap(tester, find.text('Mulai Pakai Rupopi'));
      expect(find.text('Nama minimal 2 karakter.'), findsOneWidget);
      expect(auth.needsOnboarding, isTrue);

      await tester.enterText(find.byType(TextField), 'Sari');
      useWideScreen(tester);
      await tap(tester, find.text('Mulai Pakai Rupopi'));
      await tester.pump(const Duration(seconds: 1));
      expect(auth.needsOnboarding, isFalse);
      expect(auth.displayName, 'Sari');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('semuanya dilewati: dompet bawaan yang belum diisi', (
      tester,
    ) async {
      await launch(tester);
      await tap(tester, find.text('Lewati'));
      expect(find.text('Terakhir, biar pas'), findsOneWidget);
      useWideScreen(tester);
      await tap(tester, find.text('Lewati'));
      await tester.pump(const Duration(seconds: 1));
      expect(auth.needsOnboarding, isFalse);
      expect(cloudWallets(), hasLength(3));
      expect(finance.unfilledWallets, hasLength(3));
      expect(find.text('Belum diisi'), findsWidgets);
      expect(
        events
            .where((e) => e.name == 'wallet_setup_skipped')
            .map((e) => e.params),
        [
          {'step': 'selection'},
          {'step': 'preferences'},
        ],
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('tanpa sinyal tetap sampai Beranda, lalu menyusul', (
      tester,
    ) async {
      await launch(tester);
      phone.goOffline();
      await tap(tester, find.text('BCA'));
      await tap(tester, find.text('Lanjut (1 dompet)'));
      await fill(tester, 0, '300000');
      await tap(tester, find.text('Lanjut'));
      useWideScreen(tester);
      await tap(tester, find.text('Mulai Pakai Rupopi'));
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(auth.needsOnboarding, isFalse);
      expect(finance.totalBalance, 300000);
      expect(cloudWallets(), isEmpty);

      await tester.runAsync(phone.goOnline);
      await tester.pump(const Duration(seconds: 1));
      expect(cloudWallets().values.single['balance'], 300000);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('saldo dari screenshot masuk ke dompetnya', (tester) async {
      await launch(
        tester,
        readScreenshots: () async => const [
          BalanceReading(
            candidates: [185500],
            isSure: true,
            preset: WalletPreset.gopay,
          ),
        ],
      );
      await tap(tester, find.text('BCA'));
      await tap(tester, find.text('GoPay'));
      await tap(tester, find.text('Lanjut (2 dompet)'));
      await tap(tester, find.text('Baca dari screenshot'));
      await tap(tester, find.text('Pilih screenshot'));
      expect(find.text('1 dari 2 dompet'), findsNothing);
      await tap(tester, find.text('Sudah kucek, pakai 1 saldo'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('1 dari 2 dompet'), findsOneWidget);
      expect(find.text('185.500'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('akun lama yang sudah punya dompet langsung ke Beranda', (
      tester,
    ) async {
      await launch(tester);
      await tester.runAsync(() async {
        await finance.createWallets([
          const WalletModel(
            id: 'lama',
            name: 'BCA Utama',
            type: WalletType.bank,
            accountSuffix: '7642',
            balance: 910000,
            theme: WalletCardTheme.blue,
          ),
        ]);
        await auth.updateProfile(onboardingCompleted: true);
      });
      final before = {...cloudWallets()['lama']!};
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));

      await launch(tester, isNewAccount: false, size: const Size(430, 932));
      expect(find.text('Halo, Sari!'), findsOneWidget);
      expect(find.text('Uangmu ada di mana saja?'), findsNothing);
      expect(find.textContaining('belum diisi'), findsNothing);
      expect(cloudWallets(), hasLength(1));
      expect(cloudWallets()['lama'], before);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  });

  group('dari tab Dompet', () {
    late FinanceProvider finance;

    Future<void> openHome(WidgetTester tester, Widget Function() home) async {
      tester.view.physicalSize = const Size(430, 932) * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.runAsync(() async {
        await phone.auth.createUserWithEmailAndPassword(
          email: _email,
          password: _password,
        );
        finance = openApp(phone);
        await finance.initialize(withStarters: false);
        final setup = await newSetup();
        setup
          ..add(WalletPreset.bca)
          ..add(WalletPreset.gopay);
        setup.setBalance(setup.draft.wallets.first.id, 500000);
        await finance.createWallets(setup.wallets);
      });
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<FinanceProvider>.value(value: finance),
            ChangeNotifierProvider(create: (_) => AuthProvider()),
            ChangeNotifierProvider(create: (_) => SharedWalletProvider()),
          ],
          child: MaterialApp(theme: SakuTheme.buildTheme(), home: home()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
    }

    Future<void> tap(WidgetTester tester, Finder what) async {
      await tester.ensureVisible(what);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(what);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    testWidgets('mengisi saldo yang belum diisi', (tester) async {
      await openHome(
        tester,
        () => const Scaffold(
          body: SingleChildScrollView(child: WalletCardsDeck()),
        ),
      );
      await tap(tester, find.text('1 saldo belum diisi'));
      expect(find.text('Isi Saldo Awal'), findsOneWidget);
      expect(find.text('GoPay'), findsOneWidget);
      expect(find.text('BCA'), findsNothing);
      await tester.enterText(find.byType(TextField), '0');
      await tester.pump();
      await tap(tester, find.text('Simpan 1 saldo'));
      expect(finance.unfilledWallets, isEmpty);
      expect(finance.totalBalance, 500000);
      expect(find.textContaining('saldo belum diisi'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('menambah beberapa dompet lagi', (tester) async {
      await openHome(
        tester,
        () => const Scaffold(
          body: SingleChildScrollView(child: WalletCardsDeck()),
        ),
      );
      await tap(tester, find.text('Tambah'));
      await tap(tester, find.text('Tambah beberapa dompet sekaligus'));
      await tap(tester, find.text('BCA'));
      await tap(tester, find.text('Uang tunai'));
      await tap(tester, find.text('Lanjut (2)'));
      expect(find.text('BCA 2'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, '75000');
      await tester.pump();
      await tap(tester, find.text('Simpan 2 dompet'));
      expect(finance.wallets.map((w) => w.name), [
        'BCA',
        'GoPay',
        'BCA 2',
        'Uang tunai',
      ]);
      expect(finance.totalBalance, 575000);
      expect(find.text('Dompet Baru'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('Coba Dulu memberi tahu datanya belum lengkap', (tester) async {
      await openHome(
        tester,
        () => TryFirstSimulatorPage(
          onContinueToScan: () {},
          initialPrice: 100000,
        ),
      );
      expect(find.textContaining('Hitungan ini belum lengkap'), findsOneWidget);
      expect(find.textContaining('Sisa amanmu sementara'), findsOneWidget);
      await tester.runAsync(
        () => finance.setWalletBalances({finance.unfilledWallets.single.id: 0}),
      );
      await tester.pump();
      expect(find.textContaining('Hitungan ini belum lengkap'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  });
}
