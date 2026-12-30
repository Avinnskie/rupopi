import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuflow/src/components/providers/index.dart';
import 'package:sakuflow/src/data/home_widget_snapshot.dart';
import 'package:sakuflow/src/data/index.dart';
import 'package:sakuflow/src/data/notification_model.dart';
import 'package:sakuflow/src/lib/firebase_config.dart';
import 'package:sakuflow/src/lib/home_widget_sync_service.dart';
import 'package:sakuflow/src/lib/notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_firebase.dart';

class _FakeNotifications implements LocalNotificationClient {
  List<ScheduledNotificationPlan> scheduled = const [];

  @override
  Future<void> syncScheduled(List<ScheduledNotificationPlan> plans) async =>
      scheduled = plans;

  @override
  Future<void> cancelAll() async => scheduled = const [];

  @override
  Future<bool> initialize({
    required ValueChanged<String?> onSelectPayload,
  }) async => true;

  @override
  Future<NotificationPermissionStatus> checkPermissions() async =>
      const NotificationPermissionStatus(
        notificationsEnabled: true,
        exactAlarmsEnabled: true,
      );

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<bool> requestExactAlarmPermission() async => true;

  @override
  Future<bool> openSystemNotificationSettings() async => true;

  @override
  Future<String?> getLaunchPayload() async => null;

  @override
  Future<bool> showInstant({
    required int id,
    required String title,
    required String body,
    required RupopiNotificationCategory category,
    RupopiNotificationAction action = RupopiNotificationAction.none,
  }) async => true;
}

class _FakeWidgets implements HomeWidgetBridge {
  final Map<String, Object> data = {};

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
  }) async {}

  @override
  Future<Uri?> initiallyLaunchedFromHomeWidget() async => null;

  @override
  Stream<Uri?> get widgetClicked => const Stream.empty();

  @override
  Future<bool> isRequestPinSupported() async => false;

  @override
  Future<void> requestPinWidget({required String androidName}) async {}
}

/// Setelah keluar akun, HP ini tidak lagi menyimpan catatannya.
void main() {
  late FakeCloud cloud;
  late FakePhoneCloud phone;
  late AuthProvider auth;
  late FinanceProvider finance;
  late String uid;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    cloud = FakeCloud();
    phone = await cloud.newPhone();
    FirebaseBootstrap.replaceForTesting(phone.auth, phone.firestore);
    auth = AuthProvider();
    await auth.signUpWithEmail(
      fullName: 'Penguji Satu',
      email: 'uji@contoh.id',
      password: 'rahasia123',
    );
    uid = auth.user!.uid;
    finance = FinanceProvider();
    await finance.initialize();
    await finance.updateWalletBalance('starter-bank', 750000);
  });

  tearDown(() async {
    await Future<void>.delayed(const Duration(milliseconds: 20));
    auth.dispose();
    FirebaseBootstrap.replaceForTesting(null, null);
  });

  Future<Iterable<String>> savedKeys() async =>
      (await SharedPreferences.getInstance()).getKeys();

  Future<void> note() => finance.addTransaction(
    walletId: 'starter-bank',
    title: 'Belanja rahasia',
    categoryId: 'food',
    type: TransactionType.expense,
    amount: 50000,
  );

  test('salinan catatan dan cache Firestore dikosongkan', () async {
    await note();
    expect(await savedKeys(), contains(contains(uid)));
    expect(phone.cachedPaths, isNotEmpty);

    await auth.signOut();
    expect(await savedKeys(), isNot(contains(contains(uid))));
    expect(phone.cachedPaths, isEmpty);
    expect(phone.isRunning, isTrue);

    // Masuk lagi: semuanya kembali dari server.
    await auth.signInWithEmail(email: 'uji@contoh.id', password: 'rahasia123');
    final again = FinanceProvider();
    await again.initialize();
    expect(again.walletsById['starter-bank']!.balance, 700000);
    expect(again.transactions.single.title, 'Belanja rahasia');
  });

  test('catatan yang belum terkirim tidak ikut hilang', () async {
    phone.goOffline();
    await note();
    await auth.signOut();
    expect(phone.pendingWrites, isPositive);
    expect(
      await savedKeys(),
      isNot(contains('rupopi_local_snapshot_uid_$uid')),
    );

    // Orang lain memakai HP yang sama lalu keluar: antreannya tetap ada.
    await phone.goOnline();
    await auth.signUpWithEmail(
      fullName: 'Orang Lain',
      email: 'lain@contoh.id',
      password: 'rahasia123',
    );
    await auth.signOut();
    expect(phone.pendingWrites, isPositive);

    // Pemiliknya masuk lagi, catatannya terkirim, lalu cache boleh dikosongkan.
    await auth.signInWithEmail(email: 'uji@contoh.id', password: 'rahasia123');
    expect(
      cloud.docs.values.where((d) => d['title'] == 'Belanja rahasia'),
      hasLength(1),
    );
    expect(cloud.docs['users/$uid/wallets/starter-bank']!['balance'], 700000);
    await auth.signOut();
    expect(phone.cachedPaths, isEmpty);
  });

  test('foto, pengaturan, dan pengingat buatan sendiri tetap ada', () async {
    await auth.useCharacterAvatar('asset:assets/images/goals/goal_ring.png');
    final notifications = NotificationProvider(client: _FakeNotifications());
    await notifications.initialize(scopeKey: uid);
    await notifications.addCustomReminder(
      title: 'Bayar arisan',
      scheduledAt: DateTime.now().add(const Duration(days: 2)),
    );
    await auth.signOut();
    await notifications.clearForSignOut();
    final keys = await savedKeys();
    expect(keys, contains('rupopi_notif_custom_v1_$uid'));
    expect(keys.where((k) => k.contains('avatar') && k.endsWith(uid)), isNotEmpty);
  });

  test('notifikasi tagihan dibatalkan dan riwayatnya dikosongkan', () async {
    await finance.addBillDebt(
      kind: BillDebtKind.debt,
      title: 'Utang Budi',
      counterparty: 'Budi',
      amount: 123000,
      dueDate: DateTime.now().add(const Duration(days: 3)),
    );
    final client = _FakeNotifications();
    final notifications = NotificationProvider(client: client);
    await notifications.initialize(scopeKey: uid);
    await notifications.syncWithFinance(finance, forceReschedule: true);
    expect(client.scheduled.map((p) => p.title), contains(contains('Budi')));
    expect(notifications.items, isNotEmpty);

    await notifications.clearForSignOut();
    expect(client.scheduled, isEmpty);
    expect(notifications.items, isEmpty);
    expect(notifications.scheduledPlans, isEmpty);
  });

  test('widget tidak lagi memuat saldo dan nama tagihan', () async {
    await finance.addBillDebt(
      kind: BillDebtKind.debt,
      title: 'Utang Budi',
      counterparty: 'Budi',
      amount: 123000,
      dueDate: DateTime.now().add(const Duration(days: 3)),
    );
    final bridge = _FakeWidgets();
    final widgets = HomeWidgetSyncService(bridge: bridge);
    await widgets.syncFromFinance(finance, userName: 'Penguji Satu');
    expect(bridge.data.values.join('|'), contains('750.000'));
    expect(bridge.data.values.join('|'), contains('Utang Budi'));

    await widgets.clear();
    final shown = bridge.data.values.join('|');
    expect(shown, isNot(contains('750.000')));
    expect(shown, isNot(contains('Utang Budi')));
    expect(shown, isNot(contains('Penguji')));
    expect(widgets.lastSnapshot, isA<HomeWidgetSnapshot>());
  });
}
