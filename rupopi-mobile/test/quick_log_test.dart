import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuflow/src/components/molecules/index.dart';
import 'package:sakuflow/src/components/providers/index.dart';
import 'package:sakuflow/src/data/home_widget_snapshot.dart';
import 'package:sakuflow/src/data/index.dart';
import 'package:sakuflow/src/lib/home_widget_sync_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_firebase.dart';

/// Widget Catat Cepat: sisi Dart-nya. Yang ditulis widget ditiru di sini.
void main() {
  group('tombol', () {
    final now = DateTime(2026, 12, 29, 12);
    var count = 0;
    setUp(() => count = 0);

    TransactionModel tx(
      String title,
      double amount, {
      int daysAgo = 1,
      TransactionType type = TransactionType.expense,
      String? id,
      String wallet = 'dompet',
      bool isFromReceipt = false,
      bool isEntrusted = false,
    }) => TransactionModel(
      id: id ?? 'uji${count++}',
      walletId: wallet,
      title: title,
      categoryId: 'food',
      type: type,
      amount: amount,
      isFromReceipt: isFromReceipt,
      isEntrusted: isEntrusted,
      occurredAt: now.subtract(Duration(days: daysAgo)),
    );

    List<String> buttons(List<TransactionModel> transactions) => [
      for (final item in QuickLogItem.frequent(
        transactions,
        walletIds: {'dompet'},
        now: now,
      ))
        '${item.title} ${item.amount}',
    ];

    test('yang paling sering lebih dulu, dengan nominal yang biasa', () {
      expect(
        buttons([
          tx('Parkir', 2000),
          tx('kopi', 18000, daysAgo: 1),
          tx('Kopi', 15000, daysAgo: 2),
          tx('Kopi ', 15000, daysAgo: 3),
          tx('Makan', 20000, daysAgo: 4),
          tx('Makan', 25000, daysAgo: 5),
          tx('Permen', 1000, daysAgo: 6),
        ]),
        ['kopi 15000', 'Makan 20000', 'Parkir 2000'],
      );
    });

    test('yang tidak pantas jadi tombol tidak ikut', () {
      expect(
        buttons([
          tx('Laptop', 12000000),
          tx('Struk', 50000, isFromReceipt: true),
          tx('Titipan', 50000, isEntrusted: true),
          tx('Listrik', 50000, id: 'tagihan_uji'),
          tx('Gaji', 50000, type: TransactionType.income),
          tx('Lama', 50000, daysAgo: 120),
          tx('Dibekukan', 50000, wallet: 'lain'),
        ]),
        isEmpty,
      );
    });
  });

  group('antrean', () {
    late FakeCloud cloud;
    late FinanceProvider finance;
    late _FakeWidget widget;
    late HomeWidgetSyncService service;
    late String wallet;

    setUp(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      cloud = FakeCloud();
      final phone = await cloud.newPhone();
      await phone.auth.createUserWithEmailAndPassword(
        email: 'uji@contoh.id',
        password: 'rahasia123',
      );
      finance = FinanceProvider(
        repository: FinanceRepository(
          firestore: phone.firestore,
          auth: phone.auth,
        ),
      );
      await finance.initialize();
      wallet = finance.wallets.first.id;
      await finance.updateWalletBalance(wallet, 100000);
      widget = _FakeWidget();
      service = HomeWidgetSyncService(bridge: widget);
    });

    Future<int> take([HomeWidgetSyncService? by]) =>
        (by ?? service).takeQuickLogs(finance, userName: 'Uji');

    double balance() => finance.walletsById[wallet]!.balance;

    test('masuk ke catatan dengan waktu saat disentuh', () async {
      final at = DateTime.now().subtract(const Duration(minutes: 5));
      widget.tap('a', wallet: wallet, at: at);
      widget.tap('b', wallet: wallet, title: 'Parkir', amount: 2000);

      expect(await take(), 2);
      expect(balance(), 83000);
      final tx = finance.transactions.firstWhere((t) => t.id == 'a');
      expect(tx.title, 'Kopi');
      expect(tx.categoryId, 'food');
      expect(
        tx.occurredAt.millisecondsSinceEpoch,
        at.millisecondsSinceEpoch,
      );
      expect(cloud.docs.keys.where((p) => p.endsWith('/a')), hasLength(1));
      expect(widget.done, {'a', 'b'});
    });

    test('tidak tercatat dua kali, juga setelah aplikasi dibuka ulang', () async {
      widget.tap('a', wallet: wallet);
      expect(await take(), 1);
      expect(await take(), 0);
      expect(await take(HomeWidgetSyncService(bridge: widget)), 0);
      expect(balance(), 85000);

      // Yang sudah dihapus di aplikasi tidak muncul lagi dari antrean.
      await finance.deleteTransaction('a');
      expect(await take(HomeWidgetSyncService(bridge: widget)), 0);
      expect(finance.transactions, isEmpty);
      expect(balance(), 100000);
    });

    test('yang ditolak server tetap mengantre', () async {
      widget.tap('a', wallet: wallet);
      cloud.rejects = (_, _) => true;
      expect(await take(), 0);
      expect(finance.transactions, isEmpty);
      expect(widget.done, isEmpty);

      cloud.rejects = null;
      expect(await take(), 1);
      expect(balance(), 85000);
    });

    test('dompet yang sudah tidak ada diganti dompet aktif', () async {
      widget.tap('a', wallet: 'sudah-dihapus');
      expect(await take(), 1);
      expect(finance.transactions.single.walletId, wallet);
    });

    test('dari suara bisa pemasukan, top up, dan kejadian kemarin', () async {
      final other = finance.wallets[1].id;
      await finance.updateWalletBalance(other, 0);
      final yesterday = DateTime.now().subtract(const Duration(days: 1));
      widget.say([
        QuickLogEntry(
          id: 'gaji',
          title: 'Gaji',
          amount: 50000,
          walletId: wallet,
          categoryId: 'salary',
          at: yesterday,
          type: TransactionType.income,
          note: 'Dicatat lewat suara: "gaji 50 ribu kemarin"',
        ),
        QuickLogEntry(
          id: 'topup',
          title: 'Top Up',
          amount: 30000,
          walletId: wallet,
          categoryId: 'other_expense',
          at: DateTime.now(),
          type: TransactionType.transfer,
          destinationWalletId: other,
        ),
        QuickLogEntry(
          id: 'hilang',
          title: 'Top Up',
          amount: 10000,
          walletId: wallet,
          categoryId: 'other_expense',
          at: DateTime.now(),
          type: TransactionType.transfer,
          destinationWalletId: 'sudah-dihapus',
        ),
      ]);
      expect(await take(), 3);
      expect(balance(), 100000 + 50000 - 30000 - 10000);
      expect(finance.walletsById[other]!.balance, 30000);
      final salary = finance.transactions.firstWhere((t) => t.id == 'gaji');
      expect(salary.type, TransactionType.income);
      expect(salary.occurredAt.day, yesterday.day);
      expect(salary.note, contains('kemarin'));
      expect(
        finance.transactions.firstWhere((t) => t.id == 'hilang').type,
        TransactionType.expense,
      );
    });

    test('dompet untuk catat suara dititipkan tanpa saldo', () async {
      await finance.updateWalletBalance(wallet, 98765);
      await service.syncFromFinance(finance, userName: 'Uji');
      final raw = widget.data[QuickLogState.stateKey]! as String;
      final voice = QuickVoiceContext.decode(raw);
      expect(
        [for (final w in voice.wallets) w.name],
        [for (final w in finance.activeWallets) w.name],
      );
      expect(raw, isNot(contains('98765')));
      expect(QuickVoiceContext.decode('rusak').wallets, isEmpty);

      await service.clear();
      expect(
        QuickVoiceContext.decode(
          widget.data[QuickLogState.stateKey]! as String,
        ).wallets,
        isEmpty,
      );
    });

    test('antrean yang rusak dilewati', () async {
      widget.data[QuickLogState.queueKey] = '[{"id":"x"},3,null]';
      expect(await take(), 0);
      widget.data[QuickLogState.queueKey] = 'bukan json';
      expect(await take(), 0);
      expect(finance.transactions, isEmpty);
    });

    test('totalnya ikut catatan, dan kosong setelah keluar akun', () async {
      await finance.addTransaction(
        walletId: wallet,
        title: 'Kopi',
        categoryId: 'food',
        type: TransactionType.expense,
        amount: 15000,
      );
      await finance.addTransaction(
        walletId: wallet,
        title: 'Gaji',
        categoryId: 'salary',
        type: TransactionType.income,
        amount: 500000,
      );
      await service.syncFromFinance(finance, userName: 'Uji');
      expect(widget.state['today'], 15000);
      expect(widget.state['month'], 15000);
      expect(widget.state['income'], 500000);
      expect(widget.state['items'], [
        {'t': 'Kopi', 'a': 15000, 'w': wallet, 'c': 'food'},
      ]);
      expect(
        widget.updates,
        contains(HomeWidgetSnapshot.quickLogWidgetAndroidName),
      );

      widget.tap('a', wallet: wallet);
      await service.clear();
      expect(widget.data.values.join('|'), isNot(contains('Kopi')));
      expect(widget.state['items'], isEmpty);
      expect(widget.state['today'], 0);
    });
  });

  testWidgets('contoh widgetnya muat di layar kecil', (tester) async {
    tester.view.physicalSize = const Size(960, 1800);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    const items = [
      QuickLogItem(
        title: 'Makan siang di kantin kampus',
        amount: 1250000,
        walletId: 'w',
        categoryId: 'food',
      ),
      QuickLogItem(
        title: 'Kopi',
        amount: 15000,
        walletId: 'w',
        categoryId: 'food',
      ),
      QuickLogItem(
        title: 'Parkir',
        amount: 2000,
        walletId: 'w',
        categoryId: 'food',
      ),
    ];
    for (final shown in [items, <QuickLogItem>[]]) {
      for (final isDark in [false, true]) {
        for (final isHidden in [false, true]) {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: QuickLogWidgetPreview(
                  state: QuickLogState(
                    day: '2026-12-29',
                    todayExpense: 1267000,
                    monthExpense: 123456789,
                    monthIncome: 234567890,
                    items: shown,
                    done: const {},
                  ),
                  isHidden: isHidden,
                  isDark: isDark,
                ),
              ),
            ),
          );
          expect(tester.takeException(), isNull);
          expect(
            find.text('Rp 1.267.000'),
            isHidden ? findsNothing : findsOneWidget,
          );
        }
      }
    }
  });
}

/// Penyimpanan widget di HP, dengan antrean yang biasanya ditulis widgetnya.
class _FakeWidget implements HomeWidgetBridge {
  final Map<String, Object> data = {};
  final List<String> updates = [];

  Map<String, dynamic> get state =>
      jsonDecode(data[QuickLogState.stateKey]! as String)
          as Map<String, dynamic>;

  Set<String> get done =>
      QuickLogState.decodeDone(data[QuickLogState.stateKey] as String?);

  void tap(
    String id, {
    required String wallet,
    String title = 'Kopi',
    int amount = 15000,
    DateTime? at,
  }) {
    final queue =
        jsonDecode(data[QuickLogState.queueKey] as String? ?? '[]') as List;
    queue.add({
      'id': id,
      't': title,
      'a': amount,
      'w': wallet,
      'c': 'food',
      'at': (at ?? DateTime.now()).millisecondsSinceEpoch,
    });
    data[QuickLogState.queueKey] = jsonEncode(queue);
  }

  /// Yang ditulis `QuickVoiceActivity` setelah merekam.
  void say(List<QuickLogEntry> entries) => data[QuickLogState.queueKey] =
      jsonEncode([for (final e in entries) e.toJson(now: DateTime.now())]);

  @override
  Future<void> saveData(String key, Object value) async => data[key] = value;

  @override
  Future<String?> readData(String key) async => data[key] as String?;

  @override
  Future<void> setAppGroupId(String groupId) async {}

  @override
  Future<void> updateWidget({
    required String androidName,
    required String iOSName,
  }) async => updates.add(androidName);

  @override
  Future<Uri?> initiallyLaunchedFromHomeWidget() async => null;

  @override
  Stream<Uri?> get widgetClicked => const Stream.empty();

  @override
  Future<bool> isRequestPinSupported() async => false;

  @override
  Future<void> requestPinWidget({required String androidName}) async {}
}
