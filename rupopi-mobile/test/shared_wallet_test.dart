import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/components/organisms/index.dart';
import 'package:sakuflow/src/components/providers/index.dart';
import 'package:sakuflow/src/data/index.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/shared_wallet_report.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_shared_wallets.dart';

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 5));

void main() {
  late FakeSharedServer server;
  late SharedWalletProvider avi;
  late SharedWalletProvider sinta;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    server = FakeSharedServer();
    avi = SharedWalletProvider(store: FakePhone(server, 'avi'));
    sinta = SharedWalletProvider(store: FakePhone(server, 'sinta'));
    await settle();
  });

  tearDown(() {
    avi.dispose();
    sinta.dispose();
  });

  Future<String> makeHome({double balance = 1000000}) async {
    final wallet = await avi.create(
      name: 'Rumah Tangga',
      theme: WalletCardTheme.yellow,
      balance: balance,
      myName: 'Avi',
    );
    final invite = await avi.invite(wallet.id);
    await sinta.join(await sinta.lookUp(invite.spaced), myName: 'Sinta');
    await settle();
    return wallet.id;
  }

  group('mencatat dari dua HP', () {
    test('saldo benar walau dicatat hampir bersamaan', () async {
      final id = await makeHome();
      // Contoh nyata: istri mencatat sebelum HP-nya sempat melihat catatan
      // suami. Kalau saldonya ditimpa, hasilnya jadi 950.000.
      await Future.wait([
        avi.record(id, sharedTx('a', amount: 100000)),
        sinta.record(id, sharedTx('b', amount: 50000)),
      ]);
      await settle();
      expect(avi.byId(id)!.balance, 850000);
      expect(sinta.byId(id)!.balance, 850000);
    });

    test('catatan orang lain langsung muncul dan jelas punya siapa', () async {
      final id = await makeHome();
      await sinta.record(id, sharedTx('b', title: 'Beras'));
      await settle();
      final entry = avi.entriesOf(id).single;
      expect(entry.transaction.title, 'Beras');
      expect(avi.byId(id)!.member(entry.createdBy).name, 'Sinta');
    });

    test('hanya pencatatnya yang bisa menghapus', () async {
      final id = await makeHome();
      await sinta.record(id, sharedTx('b', amount: 50000));
      await settle();
      expect(avi.canRemove(id, avi.entriesOf(id).single), isFalse);
      await avi.removeEntry(id, 'b');
      await settle();
      expect(avi.entriesOf(id), hasLength(1));
      await sinta.removeEntry(id, 'b');
      await settle();
      expect(avi.entriesOf(id), isEmpty);
      expect(avi.byId(id)!.balance, 1000000);
    });
  });

  group('undangan', () {
    test('kode hanya bisa dipakai sekali', () async {
      final wallet = await avi.create(
        name: 'Liburan',
        theme: WalletCardTheme.blue,
        balance: 0,
        myName: 'Avi',
      );
      await settle();
      final invite = await avi.invite(wallet.id);
      final budi = SharedWalletProvider(store: FakePhone(server, 'budi'));
      addTearDown(budi.dispose);
      await settle();
      await sinta.join(await sinta.lookUp(invite.code), myName: 'Sinta');
      expect(
        () => budi.lookUp(invite.code),
        throwsA(isA<SharedWalletFailure>()),
      );
    });

    test('anggota biasa tidak bisa mengundang', () async {
      final id = await makeHome();
      expect(() => sinta.invite(id), throwsA(isA<SharedWalletFailure>()));
    });

    test('kode dibaca dari ketikan maupun pesan yang ditempel', () {
      expect(SharedInviteCode.parse('k7qm-2xhd'), 'K7QM2XHD');
      expect(SharedInviteCode.parse(' K7QM 2XHD '), 'K7QM2XHD');
      expect(
        SharedInviteCode.parse(
          'Yuk catat bareng di dompet "Pasangan Seru".\n\nBuka Rupopi, lalu '
          'isi:\nK7QM-2XHD\n\nKodenya berlaku 24 jam.',
        ),
        'K7QM2XHD',
      );
      expect(SharedInviteCode.parse('halo'), isNull);
      expect(SharedInviteCode.parse('K7QM-2XH0'), isNull);
      for (var i = 0; i < 50; i++) {
        final code = SharedInviteCode.random();
        expect(SharedInviteCode.parse(code), code);
      }
    });
  });

  group('keluar', () {
    test('pemilik keluar, dompetnya jadi milik anggota lain', () async {
      final id = await makeHome();
      await avi.record(id, sharedTx('a'));
      await avi.leave(id);
      await settle();
      expect(avi.wallets, isEmpty);
      final wallet = sinta.byId(id)!;
      expect(wallet.ownerId, 'sinta');
      expect(wallet.member('avi').name, 'Avi');
      expect(sinta.entriesOf(id), hasLength(1));
      // Catatan orang yang sudah keluar boleh dirapikan pemilik baru.
      expect(sinta.canRemove(id, sinta.entriesOf(id).single), isTrue);
    });

    test('orang terakhir yang keluar menghapus dompetnya', () async {
      final id = await makeHome();
      await sinta.leave(id);
      await avi.leave(id);
      expect(server.wallets, isEmpty);
    });

    test('yang dikeluarkan langsung kehilangan akses', () async {
      final id = await makeHome();
      await avi.removeMember(id, 'sinta');
      await settle();
      expect(sinta.owns(id), isFalse);
      expect(sinta.entriesOf(id), isEmpty);
    });

    test('hapus akun ikut menghapus namanya', () async {
      final id = await makeHome();
      await sinta.leaveAllForAccountDeletion();
      await settle();
      expect(avi.byId(id)!.memberIds, ['avi']);
      expect(avi.byId(id)!.member('sinta').name, 'Akun dihapus');
    });
  });

  test('sebelum aturan server dipasang, bagian lain tetap jalan', () async {
    server.isUnknown = true;
    final phone = SharedWalletProvider(store: FakePhone(server, 'avi'));
    addTearDown(phone.dispose);
    await settle();
    expect(phone.status, SharedWalletStatus.unavailable);
    expect(phone.wallets, isEmpty);
    await phone.leaveAllForAccountDeletion();

    server.isUnknown = false;
    phone.reconnect();
    await settle();
    expect(phone.status, SharedWalletStatus.ready);
  });

  test('nama yang diganti di profil ikut berubah untuk anggota lain', () async {
    final id = await makeHome();
    sinta.setMe(name: 'Sinta Ayu');
    await settle();
    expect(avi.byId(id)!.member('sinta').name, 'Sinta Ayu');
  });

  group('laporan per orang', () {
    final month = DateTime(2026, 12);
    final day = DateTime(2026, 12, 10);

    SharedWalletModel wallet() => const SharedWalletModel(
      id: 'home',
      name: 'Rumah',
      theme: WalletCardTheme.yellow,
      balance: 0,
      ownerId: 'avi',
      memberIds: ['avi', 'sinta'],
      members: {
        'avi': SharedMember(id: 'avi', name: 'Avi'),
        'sinta': SharedMember(id: 'sinta', name: 'Sinta'),
        'budi': SharedMember(id: 'budi', name: 'Budi', hasLeft: true),
      },
    );

    SharedEntry by(String uid, TransactionModel tx) =>
        SharedEntry(createdBy: uid, transaction: tx);

    test('belanja, bagian, dan hemat voucher dihitung per orang', () {
      final report = SharedWalletReport.from(
        wallet: wallet(),
        month: month,
        entries: [
          by('avi', sharedTx('1', amount: 100000, discount: 20000, at: day)),
          by('avi', sharedTx('2', amount: 50000, category: 'food', at: day)),
          by('sinta', sharedTx('3', amount: 250000, discount: 5000, at: day)),
          by('sinta', sharedTx('4', amount: 100000, category: 'food', at: day)),
          // Setoran bukan belanja.
          by(
            'avi',
            sharedTx(
              '5',
              amount: 900000,
              type: TransactionType.income,
              category: 'other_income',
              at: day,
            ),
          ),
          // Tarikan ke dompet pribadi juga bukan.
          by(
            'sinta',
            sharedTx(
              '6',
              amount: 70000,
              type: TransactionType.transfer,
              at: day,
            ).copyWith(destinationWalletId: SharedEntry.personalWalletId),
          ),
          by('avi', sharedTx('7', amount: 400000, at: DateTime(2026, 11, 3))),
        ],
      );
      expect(report.totalSpent, 500000);
      expect(report.previousSpent, 400000);
      expect(report.members.map((m) => m.member.id), ['sinta', 'avi']);
      expect(report.members.first.spent, 350000);
      expect(report.members.first.share, closeTo(0.7, 0.001));
      expect(report.members.last.deposited, 900000);
      expect(report.totalSaved, 25000);
      expect(report.savers.map((m) => (m.member.id, m.saved)), [
        ('avi', 20000),
        ('sinta', 5000),
      ]);
      expect(report.categories.first.categoryId, 'groceries');
      expect(report.categories.first.byMember, {
        'avi': 100000,
        'sinta': 250000,
      });
    });

    test('yang sudah keluar tetap terhitung di bulan ia masih mencatat', () {
      final entries = [by('budi', sharedTx('1', amount: 30000, at: day))];
      final then = SharedWalletReport.from(
        wallet: wallet(),
        month: month,
        entries: entries,
      );
      final later = SharedWalletReport.from(
        wallet: wallet(),
        month: DateTime(2027, 1),
        entries: entries,
      );
      expect(then.members.first.member.name, 'Budi');
      expect(later.members.map((m) => m.member.id), isNot(contains('budi')));
    });
  });

  group('bersama catatan pribadi', () {
    late FinanceProvider finance;

    setUp(() async {
      finance = FinanceProvider(shared: avi);
      await finance.initialize();
    });
    tearDown(() => finance.dispose());

    test('belanja bersama tidak masuk hitungan pribadi', () async {
      final id = await makeHome();
      final expense = finance.currentMonthExpense;
      final total = finance.totalBalance;
      final count = finance.transactions.length;
      expect(finance.wallets.map((w) => w.id), isNot(contains(id)));
      expect(finance.recordWallets.last.isShared, isTrue);

      await finance.addTransaction(
        walletId: id,
        title: 'Superindo',
        categoryId: 'groceries',
        type: TransactionType.expense,
        amount: 180000,
        discountAmount: 25000,
        receiptRawText: 'KARTU 4111 1111 1111 1111',
      );
      await settle();
      expect(finance.currentMonthExpense, expense);
      expect(finance.totalBalance, total);
      expect(finance.transactions, hasLength(count));
      expect(sinta.byId(id)!.balance, 820000);
      final entry = sinta.entriesOf(id).single;
      expect(entry.transaction.discountAmount, 25000);
      expect(entry.toFirestore()['receiptRawText'], isNull);
    });

    test('setoran memindahkan uang tanpa dianggap belanja', () async {
      final id = await makeHome();
      final source = finance.wallets.first;
      final expense = finance.currentMonthExpense;
      final tx = await finance.addTransaction(
        walletId: source.id,
        destinationWalletId: id,
        title: 'Transfer ke Rumah Tangga',
        categoryId: 'other_expense',
        type: TransactionType.transfer,
        amount: 300000,
      );
      await settle();
      expect(finance.wallets.first.balance, source.balance - 300000);
      expect(finance.currentMonthExpense, expense);
      expect(avi.byId(id)!.balance, 1300000);
      expect(avi.entriesOf(id).single.transaction.type, TransactionType.income);

      // Dihapus dari dompet bersama, sisi pribadinya ikut kembali.
      await finance.deleteSharedEntry(id, tx.id);
      await settle();
      expect(finance.wallets.first.balance, source.balance);
      expect(avi.byId(id)!.balance, 1000000);
      expect(avi.entriesOf(id), isEmpty);
    });

    test('tarikan ke dompet pribadi bukan pemasukan', () async {
      final id = await makeHome();
      final target = finance.wallets.first;
      final income = finance.currentMonthIncome;
      final tx = await finance.addTransaction(
        walletId: id,
        destinationWalletId: target.id,
        title: 'Tarik',
        categoryId: 'other_expense',
        type: TransactionType.transfer,
        amount: 200000,
      );
      await settle();
      expect(finance.wallets.first.balance, target.balance + 200000);
      expect(finance.currentMonthIncome, income);
      expect(avi.byId(id)!.balance, 800000);
      expect(avi.entriesOf(id).single.transaction.isNetOutflow, isFalse);

      await finance.deleteTransaction(tx.id);
      await settle();
      expect(finance.wallets.first.balance, target.balance);
      expect(avi.byId(id)!.balance, 1000000);
    });

    test('kalau server menolak, dompet pribadi tidak ikut berkurang', () async {
      final id = await makeHome();
      final before = finance.wallets.first.balance;
      server.outage = 'Tidak ada sambungan internet.';
      await expectLater(
        finance.addTransaction(
          walletId: finance.wallets.first.id,
          destinationWalletId: id,
          title: 'Setor',
          categoryId: 'other_expense',
          type: TransactionType.transfer,
          amount: 100000,
        ),
        throwsA(isA<SharedWalletFailure>()),
      );
      expect(finance.wallets.first.balance, before);
    });
  });

  group('tampilan', () {
    late FinanceProvider finance;

    setUp(() => finance = FinanceProvider(shared: avi));
    tearDown(() => finance.dispose());

    Future<void> open(
      WidgetTester tester,
      Widget page, {
      SharedWalletProvider? shared,
    }) async {
      tester.view.physicalSize = const Size(390, 844) * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.runAsync(finance.initialize);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>(create: (_) => AuthProvider()),
            ChangeNotifierProvider<SharedWalletProvider>.value(
              value: shared ?? avi,
            ),
            ChangeNotifierProvider<FinanceProvider>.value(value: finance),
          ],
          child: MaterialApp(theme: SakuTheme.buildTheme(), home: page),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }

    testWidgets('perbandingan belanja dan voucher tiap orang', (tester) async {
      final id = (await tester.runAsync(makeHome))!;
      await tester.runAsync(() async {
        await avi.record(id, sharedTx('a', amount: 120000, discount: 30000));
        await sinta.record(
          id,
          sharedTx('b', amount: 300000, title: 'Token Listrik'),
        );
        await settle();
      });
      await open(tester, SharedWalletPage(walletId: id));

      expect(find.text('Kamu dan Sinta'), findsOneWidget);
      expect(find.text('Rp 580.000'), findsOneWidget);
      expect(
        find.text('Sinta belanja Rp 180.000 lebih banyak'),
        findsOneWidget,
      );
      expect(find.text('Voucher memotong Rp 30.000'), findsOneWidget);
      expect(find.text('1 voucher'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(find.text('Token Listrik'));
      await tester.tap(find.text('Token Listrik'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Dicatat oleh'), findsOneWidget);
      expect(find.text('Hapus Transaksi'), findsNothing);
    });

    testWidgets('halaman anggota bisa disaring ke voucher', (tester) async {
      final id = (await tester.runAsync(makeHome))!;
      await tester.runAsync(() async {
        await avi.record(
          id,
          sharedTx('a', amount: 90000, discount: 10000, title: 'Kopi Diskon'),
        );
        await avi.record(id, sharedTx('b', title: 'Parkir'));
        await settle();
      });
      final now = DateTime.now();
      await open(
        tester,
        SharedMemberPage(
          walletId: id,
          memberId: 'avi',
          month: DateTime(now.year, now.month),
        ),
      );
      expect(find.text('Parkir'), findsOneWidget);
      await tester.ensureVisible(find.text('Pakai voucher'));
      await tester.tap(find.text('Pakai voucher'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Parkir'), findsNothing);
      expect(find.text('Kopi Diskon'), findsOneWidget);
    });

    testWidgets('membuat dompet langsung diarahkan mengundang', (tester) async {
      await open(tester, const SharedWalletFormPage());
      await tester.tap(find.text('Buat dan Undang'));
      await tester.pump();
      expect(find.text('Nama dompet perlu diisi'), findsOneWidget);

      await tester.enterText(find.byType(TextField).last, 'Rumah Tangga');
      await tester.tap(find.text('Buat dan Undang'));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(find.text('Ajak satu orang ke Rumah Tangga'), findsOneWidget);
      expect(find.textContaining('K7QM-2XH'), findsOneWidget);
      expect(server.wallets.values.single.ownerId, 'avi');
    });

    testWidgets('gabung menampilkan dulu dompet siapa', (tester) async {
      late String code;
      await tester.runAsync(() async {
        final wallet = await avi.create(
          name: 'Liburan Bali',
          theme: WalletCardTheme.blue,
          balance: 0,
          myName: 'Avi',
        );
        await settle();
        code = (await avi.invite(wallet.id)).spaced;
      });
      await open(tester, const SharedJoinPage(), shared: sinta);
      await tester.enterText(find.byType(TextField), 'salah');
      await tester.tap(find.text('Cek Kode'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.textContaining('contohnya K7QM-2XHD'), findsOneWidget);

      await tester.enterText(find.byType(TextField), code);
      await tester.tap(find.text('Cek Kode'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Avi mengajakmu ke Liburan Bali'), findsOneWidget);
      expect(server.wallets.values.single.memberIds, ['avi']);

      await tester.tap(find.text('Gabung'));
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(server.wallets.values.single.memberIds, ['avi', 'sinta']);
    });

    testWidgets('dompet bersama bisa dipilih saat mencatat', (tester) async {
      final id = (await tester.runAsync(makeHome))!;
      await open(tester, TransactionCalculatorPage(initialWalletId: id));
      expect(find.text('Rumah Tangga'), findsOneWidget);
    });

    testWidgets('mode tamu diarahkan masuk dulu', (tester) async {
      final guest = SharedWalletProvider(store: FakePhone(server, null));
      addTearDown(guest.dispose);
      await open(
        tester,
        const Scaffold(body: SharedWalletsSection()),
        shared: guest,
      );
      expect(find.text('Masuk dulu untuk mulai'), findsOneWidget);
      expect(find.text('Buat dompet bersama'), findsNothing);
    });
  });

  test('jumlah anggota dibatasi sama dengan server', () {
    expect(SharedWalletModel.maxMembers, 8);
  });
}
