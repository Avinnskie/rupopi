import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/components/organisms/notification_center_sheet.dart';
import 'package:sakuflow/src/components/providers/finance_provider.dart';
import 'package:sakuflow/src/components/providers/notification_provider.dart';
import 'package:sakuflow/src/data/bill_debt_model.dart';
import 'package:sakuflow/src/data/notification_model.dart';
import 'package:sakuflow/src/data/transaction_model.dart';
import 'package:sakuflow/src/lib/finance_planner_engine.dart';
import 'package:sakuflow/src/lib/notification_planner.dart';
import 'package:sakuflow/src/lib/notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeLocalNotificationClient implements LocalNotificationClient {
  bool initialized = false;
  bool permissionRequested = false;
  bool exactAlarmPermissionRequested = false;
  bool notificationsEnabled = true;
  bool exactAlarmsEnabled = true;
  String? launchPayload;
  int cancelAllCount = 0;
  int syncScheduledCount = 0;
  List<ScheduledNotificationPlan> lastScheduled = const [];
  final List<({int id, String title, String body, RupopiNotificationCategory category})>
      instantSent = [];
  ValueChanged<String?>? payloadHandler;

  @override
  Future<bool> initialize({
    required ValueChanged<String?> onSelectPayload,
  }) async {
    initialized = true;
    payloadHandler = onSelectPayload;
    return true;
  }

  @override
  Future<NotificationPermissionStatus> checkPermissions() async {
    return NotificationPermissionStatus(
      notificationsEnabled: notificationsEnabled,
      exactAlarmsEnabled: exactAlarmsEnabled,
    );
  }

  @override
  Future<bool> requestPermission() async {
    permissionRequested = true;
    notificationsEnabled = true;
    return true;
  }

  @override
  Future<bool> requestExactAlarmPermission() async {
    exactAlarmPermissionRequested = true;
    exactAlarmsEnabled = true;
    return true;
  }

  @override
  Future<bool> openSystemNotificationSettings() async => true;

  @override
  Future<String?> getLaunchPayload() async => launchPayload;

  @override
  Future<bool> showInstant({
    required int id,
    required String title,
    required String body,
    required RupopiNotificationCategory category,
    RupopiNotificationAction action = RupopiNotificationAction.none,
  }) async {
    if (!notificationsEnabled) return false;
    instantSent.add((id: id, title: title, body: body, category: category));
    return true;
  }

  @override
  Future<void> syncScheduled(List<ScheduledNotificationPlan> plans) async {
    syncScheduledCount++;
    lastScheduled = List.unmodifiable(plans);
  }

  @override
  Future<void> cancelAll() async {
    cancelAllCount++;
    lastScheduled = const [];
  }
}

void main() {
  group('RupopiNotificationPlanner smart scheduling & inbox', () {
    test(
      'schedules today reminder when user has not logged today, and skips today once a transaction is logged',
      () {
        final now = DateTime(2026, 12, 19, 14, 0); // 14:00, before 20:00 slot
        const prefs = NotificationPreferences(
          enabled: true,
          dailyNoLogReminder: true,
          dailyReminderHour: 20,
          dailyReminderMinute: 0,
          billReminders: false,
          weeklyCheckIn: false,
          paydaySavingsReminder: false,
        );
        const activeStreak = LoggingStreakSummary(
          currentStreakDays: 4,
          longestStreakDays: 6,
          totalActiveDays: 10,
          loggedToday: false,
          recentDays: [],
          status: LoggingStreakStatus.atRisk,
          tagline: 'Jangan putus',
        );

        // 1. No transaction today -> first reminder fires TODAY at 20:00 with streak message
        final plansNoLog = RupopiNotificationPlanner.buildScheduledPlans(
          preferences: prefs,
          transactions: const [],
          billsDebts: const [],
          streak: activeStreak,
          allowanceCycleDay: 25,
          customReminders: const [],
          now: now,
        );
        expect(plansNoLog.length, 3);
        expect(plansNoLog.first.scheduledAt, DateTime(2026, 12, 19, 20, 0));
        expect(plansNoLog.first.title, contains('4 hari'));

        // 2. User logs a transaction today -> today's reminder is skipped; starts TOMORROW at 20:00
        final todayTx = TransactionModel(
          id: 'tx_today',
          walletId: 'w1',
          title: 'Kopi Pagi',
          categoryId: 'food',
          type: TransactionType.expense,
          amount: 22000,
          occurredAt: DateTime(2026, 12, 19, 15, 30),
        );
        final plansAfterLog = RupopiNotificationPlanner.buildScheduledPlans(
          preferences: prefs,
          transactions: [todayTx],
          billsDebts: const [],
          streak: activeStreak,
          allowanceCycleDay: 25,
          customReminders: const [],
          now: now,
        );
        expect(plansAfterLog.length, 3);
        expect(plansAfterLog.first.scheduledAt, DateTime(2026, 12, 20, 20, 0));
      },
    );

    test(
      'schedules bills (H-1 & due day), weekly check-in, payday savings, and custom reminders',
      () {
        final now = DateTime(2026, 12, 19, 10, 0); // Saturday
        const prefs = NotificationPreferences(
          enabled: true,
          dailyNoLogReminder: false,
          billReminders: true,
          weeklyCheckIn: true,
          paydaySavingsReminder: true,
        );
        final bills = [
          BillDebtModel(
            id: 'b1',
            title: 'Tagihan Listrik',
            counterparty: 'PLN',
            amount: 350000,
            dueDate: DateTime(2026, 12, 22),
            kind: BillDebtKind.bill,
          ),
          BillDebtModel(
            id: 'b2',
            title: 'WiFi Lunas',
            counterparty: 'IndiHome',
            amount: 320000,
            paidAmount: 320000,
            dueDate: DateTime(2026, 12, 21),
            kind: BillDebtKind.bill,
            status: SettlementStatus.paid,
          ),
        ];
        final custom = [
          CustomReminderModel(
            id: 'c1',
            title: 'Bayar Uang Kas',
            note: 'Transfer ke bendahara',
            scheduledAt: DateTime(2026, 12, 20, 18, 30),
            repeatDaily: false,
            isEnabled: true,
          ),
        ];

        final plans = RupopiNotificationPlanner.buildScheduledPlans(
          preferences: prefs,
          transactions: const [],
          billsDebts: bills,
          streak: const LoggingStreakSummary(
            currentStreakDays: 0,
            longestStreakDays: 0,
            totalActiveDays: 0,
            loggedToday: false,
            recentDays: [],
            status: LoggingStreakStatus.freshStart,
            tagline: '',
          ),
          allowanceCycleDay: 25,
          customReminders: custom,
          now: now,
        );

        // 2 bill reminders (H-1 + due day for unpaid b1 only) + 1 weekly + 1 payday + 1 custom = 5
        expect(plans.length, 5);
        expect(
          plans.where((p) => p.category == RupopiNotificationCategory.billDue).length,
          2,
        );
        expect(
          plans
              .where((p) => p.category == RupopiNotificationCategory.weeklyCheckIn)
              .single
              .repeatWeekly,
          isTrue,
        );
        expect(
          plans
              .where((p) => p.category == RupopiNotificationCategory.savingsPayday)
              .single
              .scheduledAt,
          DateTime(2026, 12, 25, 9, 0),
        );
        expect(
          plans
              .where((p) => p.category == RupopiNotificationCategory.customReminder)
              .single
              .title,
          'Bayar Uang Kas',
        );
      },
    );
  });

  group('NotificationProvider & NotificationCenterSheet UI', () {
    test(
      'triggers instant budget threshold notification once and manages custom reminders',
      () async {
        SharedPreferences.setMockInitialValues({});
        final fakeClient = _FakeLocalNotificationClient();
        final finance = FinanceProvider();
        await finance.initialize();

        final now = DateTime.now();
        final provider = NotificationProvider(
          client: fakeClient,
          clock: () => now,
        );
        await provider.initialize(scopeKey: 'test_uid', allowanceCycleDay: 25);

        // Set tight budget on entertainment category and record expense exceeding 100%
        await finance.upsertBudget(
          categoryId: 'entertainment',
          limitAmount: 100000,
        );
        await provider.syncWithFinance(
          finance,
          allowanceCycleDay: 25,
          emitInstantBudgetAlerts: false,
        );
        fakeClient.instantSent.clear();

        await finance.addTransaction(
          walletId: finance.wallets.first.id,
          title: 'Tiket Bioskop',
          categoryId: 'entertainment',
          type: TransactionType.expense,
          amount: 120000,
          occurredAt: now,
        );
        await provider.syncWithFinance(finance, allowanceCycleDay: 25);

        expect(
          fakeClient.instantSent.any(
            (n) =>
                n.category == RupopiNotificationCategory.budgetAlert &&
                n.title.toLowerCase().contains('terlampaui'),
          ),
          isTrue,
        );

        // Second sync must NOT duplicate the same instant budget alert
        final countBefore = fakeClient.instantSent.length;
        await provider.syncWithFinance(finance, allowanceCycleDay: 25);
        expect(fakeClient.instantSent.length, countBefore);

        // Add custom reminder & verify scheduled
        await provider.addCustomReminder(
          title: 'Cek tagihan kos',
          note: 'Bayar sebelum tgl 5',
          scheduledAt: now.add(const Duration(hours: 3)),
        );
        expect(provider.customReminders.length, 1);
        expect(
          fakeClient.lastScheduled.any((p) => p.title == 'Cek tagihan kos'),
          isTrue,
        );

        // Disable master switch -> cancels all OS notifications
        await provider.updatePreferences(
          provider.preferences.copyWith(enabled: false),
        );
        expect(fakeClient.cancelAllCount, greaterThanOrEqualTo(1));
        expect(fakeClient.lastScheduled, isEmpty);
      },
    );

    testWidgets(
      'NotificationCenterSheet renders Inbox & Pengingat tabs cleanly at 360x780 with zero overflow',
      (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});
        tester.view.physicalSize = const Size(1080, 2340);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final fakeClient = _FakeLocalNotificationClient();
        final finance = FinanceProvider();
        await finance.initialize();

        final now = DateTime.now();
        final notifProvider = NotificationProvider(
          client: fakeClient,
          clock: () => now,
        );
        await notifProvider.initialize(scopeKey: 'ui_test', allowanceCycleDay: 1);
        await notifProvider.syncWithFinance(
          finance,
          allowanceCycleDay: 1,
          emitInstantBudgetAlerts: false,
        );

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<FinanceProvider>.value(value: finance),
              ChangeNotifierProvider<NotificationProvider>.value(
                value: notifProvider,
              ),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: Builder(
                  builder: (ctx) => Center(
                    child: ElevatedButton(
                      onPressed: () => NotificationCenterSheet.show(ctx),
                      child: const Text('Buka Notifikasi'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Buka Notifikasi'));
        await tester.pumpAndSettle();

        expect(find.text('Notifikasi'), findsWidgets);
        expect(find.text('Pengingat'), findsOneWidget);

        // Switch to Pengingat tab -> verify automatic toggles & custom reminder creator
        await tester.tap(find.text('Pengingat'));
        await tester.pumpAndSettle();
        expect(find.text('Aktifkan Notifikasi'), findsOneWidget);
        expect(find.text('Pengingat Catat Harian'), findsOneWidget);
        expect(find.text('20:00'), findsOneWidget);
        expect(find.text('PENGINGAT LAINNYA'), findsOneWidget);

        // Open custom reminder creation sheet -> validate empty title alert -> save valid reminder
        await tester.ensureVisible(find.text('Tambah'));
        await tester.tap(find.text('Tambah'));
        await tester.pumpAndSettle();
        expect(find.text('Pengingat Baru'), findsOneWidget);

        await tester.tap(find.text('Simpan Pengingat'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          find.text('Judul pengingat perlu diisi terlebih dahulu.'),
          findsOneWidget,
        );

        await tester.enterText(find.byType(TextField).first, 'Bayar Arisan');
        await tester.tap(find.text('Simpan Pengingat'));
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byType(NotificationCenterSheet),
            matching: find.text('Bayar Arisan'),
          ),
          findsOneWidget,
        );

        // Trigger instant test notification
        await tester.ensureVisible(find.text('Kirim Uji Notifikasi'));
        await tester.tap(find.text('Kirim Uji Notifikasi'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(fakeClient.instantSent, isNotEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'shows exact-alarm setup banner when Android exact alarms are disabled and reschedules once granted',
      (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});
        tester.view.physicalSize = const Size(1080, 2340);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final fakeClient = _FakeLocalNotificationClient()
          ..exactAlarmsEnabled = false
          ..launchPayload = RupopiNotificationAction.openBills.payload;
        final finance = FinanceProvider();
        await finance.initialize();

        final notifProvider = NotificationProvider(client: fakeClient);
        await notifProvider.initialize(scopeKey: 'exact_test');
        await notifProvider.syncWithFinance(
          finance,
          allowanceCycleDay: 1,
          emitInstantBudgetAlerts: false,
        );

        expect(notifProvider.exactAlarmsGranted, isFalse);
        expect(notifProvider.needsSystemSetup, isTrue);
        expect(
          notifProvider.consumePendingTapAction(),
          RupopiNotificationAction.openBills,
        );

        final syncBefore = fakeClient.syncScheduledCount;

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<FinanceProvider>.value(value: finance),
              ChangeNotifierProvider<NotificationProvider>.value(
                value: notifProvider,
              ),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: Builder(
                  builder: (ctx) => Center(
                    child: ElevatedButton(
                      onPressed: () => NotificationCenterSheet.show(
                        ctx,
                        initialTab: NotificationCenterTab.settings,
                      ),
                      child: const Text('Buka Pengingat'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Buka Pengingat'));
        await tester.pumpAndSettle();

        expect(find.text('Izinkan jadwal tepat waktu'), findsOneWidget);
        await tester.tap(find.text('Izinkan'));
        await tester.pumpAndSettle();

        expect(fakeClient.exactAlarmPermissionRequested, isTrue);
        expect(notifProvider.exactAlarmsGranted, isTrue);
        expect(fakeClient.syncScheduledCount, greaterThan(syncBefore));
        expect(find.text('Izinkan jadwal tepat waktu'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
