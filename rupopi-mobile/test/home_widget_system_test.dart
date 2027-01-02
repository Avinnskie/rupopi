import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/components/organisms/home_widget_settings_page.dart';
import 'package:sakuflow/src/components/providers/auth_provider.dart';
import 'package:sakuflow/src/components/providers/finance_provider.dart';
import 'package:sakuflow/src/data/bill_debt_model.dart';
import 'package:sakuflow/src/data/budget_model.dart';
import 'package:sakuflow/src/data/home_widget_snapshot.dart';
import 'package:sakuflow/src/data/savings_goal_model.dart';
import 'package:sakuflow/src/data/transaction_model.dart';
import 'package:sakuflow/src/lib/finance_planner_engine.dart';
import 'package:sakuflow/src/lib/home_widget_sync_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeHomeWidgetBridge implements HomeWidgetBridge {
  String? appGroupId;
  final Map<String, Object> storage = <String, Object>{};
  final List<({String androidName, String iOSName})> updates = [];
  final StreamController<Uri?> _clickController =
      StreamController<Uri?>.broadcast();
  Uri? initialUri;
  bool pinSupported = true;
  final List<String> pinnedAndroidWidgets = [];

  void emitClick(Uri uri) => _clickController.add(uri);

  @override
  Future<void> setAppGroupId(String groupId) async {
    appGroupId = groupId;
  }

  @override
  Future<void> saveData(String key, Object value) async {
    storage[key] = value;
  }

  @override
  Future<String?> readData(String key) async => storage[key] as String?;

  @override
  Future<void> updateWidget({
    required String androidName,
    required String iOSName,
  }) async {
    updates.add((androidName: androidName, iOSName: iOSName));
  }

  @override
  Future<Uri?> initiallyLaunchedFromHomeWidget() async => initialUri;

  @override
  Stream<Uri?> get widgetClicked => _clickController.stream;

  @override
  Future<bool> isRequestPinSupported() async => pinSupported;

  @override
  Future<void> requestPinWidget({required String androidName}) async {
    pinnedAndroidWidgets.add(androidName);
  }
}

void main() {
  group('HomeWidgetAction & HomeWidgetSnapshot', () {
    test('parses all Rupopi widget deep-link URIs accurately', () {
      for (final action in HomeWidgetAction.values) {
        expect(HomeWidgetActionX.fromUri(action.deepLinkUri), action);
      }
      expect(
        HomeWidgetActionX.fromUri(Uri.parse('rupopi://widget/catat?homeWidget')),
        HomeWidgetAction.catat,
      );
      expect(
        HomeWidgetActionX.fromUri(Uri.parse('rupopi://widget/scan?homeWidget')),
        HomeWidgetAction.scan,
      );
      expect(
        HomeWidgetActionX.fromUri(Uri.parse('rupopi://widget/suara?homeWidget')),
        HomeWidgetAction.suara,
      );
      expect(HomeWidgetActionX.fromUri(null), isNull);
    });

    test(
      'builds live snapshot and masks monetary values cleanly when hideBalance is enabled',
      () {
        final now = DateTime(2026, 12, 19, 14, 30);
        final streak = LoggingStreakSummary(
          currentStreakDays: 5,
          longestStreakDays: 8,
          totalActiveDays: 14,
          loggedToday: true,
          status: LoggingStreakStatus.onFire,
          recentDays: [
            StreakDayStatus(
              date: DateTime(2026, 12, 15),
              shortLabel: 'Sel',
              isCompleted: true,
              isToday: false,
            ),
            StreakDayStatus(
              date: DateTime(2026, 12, 16),
              shortLabel: 'Rab',
              isCompleted: true,
              isToday: false,
            ),
            StreakDayStatus(
              date: DateTime(2026, 12, 17),
              shortLabel: 'Kam',
              isCompleted: true,
              isToday: false,
            ),
            StreakDayStatus(
              date: DateTime(2026, 12, 18),
              shortLabel: 'Jum',
              isCompleted: true,
              isToday: false,
            ),
            StreakDayStatus(
              date: DateTime(2026, 12, 19),
              shortLabel: 'Sab',
              isCompleted: true,
              isToday: true,
            ),
          ],
          tagline: 'Mantap!',
        );
        final goals = [
          SavingsGoalModel(
            id: 'g1',
            title: 'Dana Darurat',
            targetAmount: 5000000,
            currentAmount: 3500000,
            colorHex: '#111315',
            iconKey: 'shield',
          ),
          SavingsGoalModel(
            id: 'g2',
            title: 'Ke Bandung',
            targetAmount: 2000000,
            currentAmount: 800000,
            colorHex: '#111315',
            iconKey: 'travel',
          ),
        ];
        final budgets = [
          BudgetModel(
            id: 'bg1',
            categoryId: 'food',
            monthKey: '2026-12',
            limitAmount: 1000000,
          ),
        ];
        final bills = [
          BillDebtModel(
            id: 'b1',
            title: 'Listrik & Air',
            counterparty: 'PLN',
            amount: 350000,
            dueDate: DateTime(2026, 12, 21),
            kind: BillDebtKind.bill,
          ),
        ];

        final txs = [
          TransactionModel(
            id: 't1',
            walletId: 'w1',
            title: 'Kopi',
            categoryId: 'food',
            type: TransactionType.expense,
            amount: 25000,
            occurredAt: DateTime(2026, 12, 19, 9, 0),
          ),
          TransactionModel(
            id: 't2',
            walletId: 'w1',
            title: 'Makan',
            categoryId: 'food',
            type: TransactionType.expense,
            amount: 40000,
            occurredAt: DateTime(2026, 12, 17, 12, 0),
          ),
        ];

        final visible = HomeWidgetSnapshot.fromFinance(
          userName: 'Abin Pratama',
          totalBalance: 2450000,
          safeToSpend: 820000,
          monthlyExpense: 1100000,
          monthlyVoucherSavings: 248000,
          hideBalance: false,
          streak: streak,
          savingsGoals: goals,
          billsDebts: bills,
          currentMonthBudgets: budgets,
          spendByCategory: const {'food': 850000},
          transactions: txs,
          now: now,
        );
        expect(visible.userName, 'Abin');
        expect(visible.totalBalanceText, 'Rp 2.450.000');
        expect(visible.voucherSavingsText, 'Hemat Rp 248rb');
        expect(visible.streakHeadline, '5 Hari');
        expect(visible.streakDaysMask, '11111');
        expect(visible.savingsTitle, 'Dana Darurat');
        expect(visible.savingsProgressPct, 70);
        expect(visible.savingsGoals.length, 2);
        expect(visible.billTitle, 'Listrik & Air');
        expect(visible.billIsUrgent, isTrue);
        expect(visible.budgetUsedPct, 85);
        expect(visible.budgetIsWarning, isTrue);
        expect(visible.dailyExpenses7d, [0, 0, 0, 0, 40000, 0, 25000]);
        expect(visible.dailyLabels7d, 'Mg,Sn,Sl,Rb,Km,Jm,Sb');
        expect(
          visible.toStorageMap()['rupopi_daily_expenses_7d'],
          '[0,0,0,0,40000,0,25000]',
        );

        final hidden = HomeWidgetSnapshot.fromFinance(
          userName: 'Abin Pratama',
          totalBalance: 2450000,
          safeToSpend: 820000,
          monthlyExpense: 1100000,
          hideBalance: true,
          streak: streak,
          savingsGoals: goals,
          billsDebts: bills,
          transactions: txs,
          now: now,
        );
        expect(hidden.totalBalanceText, 'Rp ------');
        expect(hidden.safeToSpendText, 'Saldo disembunyikan');
        expect(hidden.savingsCollectedText, 'Rp ---');
        expect(hidden.dailyExpenses7d, [0, 0, 0, 0, 0, 0, 0]);
        expect(hidden.toStorageMap().values.any((v) => '$v'.contains('•')), isFalse);
      },
    );
  });

  group('HomeWidgetSyncService & HomeWidgetSettingsPage UI', () {
    test(
      'syncs all widgets to native bridge, deduplicates unchanged syncs, and streams deep-link clicks',
      () async {
        SharedPreferences.setMockInitialValues({});
        final bridge = _FakeHomeWidgetBridge();
        final finance = FinanceProvider();
        await finance.initialize();

        final service = HomeWidgetSyncService(bridge: bridge);
        await service.initialize();
        expect(bridge.appGroupId, HomeWidgetSnapshot.appGroupId);

        await service.syncFromFinance(finance, userName: 'Abin');
        expect(bridge.storage['rupopi_user_name'], 'Abin');
        expect(bridge.updates.length, 5);
        expect(
          bridge.updates.map((u) => u.androidName).toSet(),
          {
            HomeWidgetSnapshot.streakWidgetAndroidName,
            HomeWidgetSnapshot.streakWideWidgetAndroidName,
            HomeWidgetSnapshot.quickSummaryWidgetAndroidName,
            HomeWidgetSnapshot.goalsBillsWidgetAndroidName,
            HomeWidgetSnapshot.quickLogWidgetAndroidName,
          },
        );
        expect(
          bridge.updates.map((u) => u.iOSName).toSet(),
          {
            HomeWidgetSnapshot.streakWidgetIosKind,
            HomeWidgetSnapshot.quickSummaryWidgetIosKind,
            HomeWidgetSnapshot.goalsBillsWidgetIosKind,
          },
        );

        // Second sync without changes is deduplicated
        await service.syncFromFinance(finance, userName: 'Abin');
        expect(bridge.updates.length, 5);

        // Enabling privacy mode forces refresh with masked balance
        await service.setHideBalanceOnWidget(
          true,
          finance: finance,
          userName: 'Abin',
        );
        expect(bridge.updates.length, 10);
        expect(bridge.storage['rupopi_hide_balance'], isTrue);
        expect(bridge.storage['rupopi_total_balance_text'], 'Rp ------');

        // Verify deep-link click stream
        final received = <HomeWidgetAction>[];
        final sub = service.actionClicks.listen(received.add);
        bridge.emitClick(HomeWidgetAction.scan.deepLinkUri);
        bridge.emitClick(HomeWidgetAction.suara.deepLinkUri);
        await Future<void>.delayed(Duration.zero);
        expect(received, [HomeWidgetAction.scan, HomeWidgetAction.suara]);
        await sub.cancel();
      },
    );

    testWidgets(
      'HomeWidgetSettingsPage renders all widget previews cleanly at 360x780 with zero overflow',
      (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});
        tester.view.physicalSize = const Size(1080, 2340);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final bridge = _FakeHomeWidgetBridge();
        final service = HomeWidgetSyncService(bridge: bridge);
        final finance = FinanceProvider();
        await finance.initialize();
        final auth = AuthProvider();

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>.value(value: auth),
              ChangeNotifierProvider<FinanceProvider>.value(value: finance),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: Builder(
                  builder: (ctx) => Center(
                    child: ElevatedButton(
                      onPressed: () => HomeWidgetSettingsPage.open(
                        ctx,
                        syncService: service,
                      ),
                      child: const Text('Buka Widget'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Buka Widget'));
        await tester.pumpAndSettle();

        expect(find.text('Widget Homescreen'), findsOneWidget);
        expect(find.text('Catat Cepat (4x2)'), findsOneWidget);
        expect(find.text('Streak & Rupi Panjang (4x2)'), findsOneWidget);
        expect(find.text('Streak & Rupi (2x2)'), findsOneWidget);
        expect(find.text('Saldo & Pintasan Cepat (4x2)'), findsOneWidget);
        expect(find.text('Tabungan & Tagihan (4x2)'), findsOneWidget);
        expect(find.text('Catat'), findsOneWidget);
        expect(find.text('Scan'), findsOneWidget);
        expect(find.text('Suara'), findsNWidgets(2));
        expect(find.text('Catat Suara'), findsOneWidget);
        expect(find.text('Top Up'), findsOneWidget);
        expect(find.text('Ekspresi Rupi di Homescreen'), findsOneWidget);

        // Toggle privacy switch -> live preview masks balance & switches 2x2 Hero to Rahasia aman
        await tester.tap(find.byType(Switch));
        await tester.pumpAndSettle();
        expect(find.text('Rp ------'), findsNWidgets(2));
        expect(find.text('Rahasia aman'), findsWidgets);

        // Switch mood preview chip -> Rawan activates spotlight card
        await tester.ensureVisible(find.text('Rawan'));
        await tester.tap(find.text('Rawan'));
        await tester.pumpAndSettle();
        expect(find.text('Jangan putus!'), findsWidgets);

        // Default preview theme is dark -> switch to Terang and verify sync
        await tester.ensureVisible(find.text('Terang'));
        await tester.tap(find.text('Terang'));
        await tester.pumpAndSettle();
        expect(bridge.storage['rupopi_widget_dark_theme'], isFalse);
        expect(find.byIcon(Icons.dark_mode_rounded), findsWidgets);

        await tester.ensureVisible(find.text('Gelap'));
        await tester.tap(find.text('Gelap'));
        await tester.pumpAndSettle();
        expect(bridge.storage['rupopi_widget_dark_theme'], isTrue);

        // Tap sync button
        await tester.ensureVisible(find.text('Perbarui Widget Sekarang'));
        await tester.tap(find.text('Perbarui Widget Sekarang'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(bridge.updates, isNotEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    test(
      'FinanceProvider caches derived summaries until data changes',
      () async {
        SharedPreferences.setMockInitialValues({});
        final finance = FinanceProvider();
        await finance.initialize();

        final firstSafe = finance.safeToSpendSummary;
        final secondSafe = finance.safeToSpendSummary;
        expect(identical(firstSafe, secondSafe), isTrue);

        final firstStreak = finance.loggingStreak;
        expect(identical(firstStreak, finance.loggingStreak), isTrue);

        final firstSpend = finance.currentMonthSpendByCategory;
        expect(identical(firstSpend, finance.currentMonthSpendByCategory), isTrue);

        final wallet = finance.activeWallets.first;
        await finance.addTransaction(
          walletId: wallet.id,
          title: 'Kopi Pagi',
          categoryId: 'food',
          type: TransactionType.expense,
          amount: 15000,
        );
        expect(identical(firstSafe, finance.safeToSpendSummary), isFalse);
        expect(identical(firstSpend, finance.currentMonthSpendByCategory), isFalse);
      },
    );
  });
}
