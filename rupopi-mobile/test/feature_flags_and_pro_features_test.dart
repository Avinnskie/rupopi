import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/app/account_page.dart';
import 'package:sakuflow/src/components/organisms/notification_auto_capture_page.dart';
import 'package:sakuflow/src/components/organisms/split_bill_page.dart';
import 'package:sakuflow/src/components/providers/app_lock_provider.dart';
import 'package:sakuflow/src/components/providers/appearance_provider.dart';
import 'package:sakuflow/src/components/providers/auth_provider.dart';
import 'package:sakuflow/src/components/providers/feature_flag_provider.dart';
import 'package:sakuflow/src/components/providers/finance_provider.dart';
import 'package:sakuflow/src/components/providers/notification_provider.dart';
import 'package:sakuflow/src/components/providers/split_bill_provider.dart';
import 'package:sakuflow/src/data/transaction_model.dart';
import 'package:sakuflow/src/data/user_profile_model.dart';
import 'package:sakuflow/src/lib/bank_notification_parser.dart';
import 'package:sakuflow/src/lib/beta_api_client.dart';
import 'package:sakuflow/src/lib/feature_environment.dart';
import 'package:sakuflow/src/lib/shared_wallet_monitor_prefs.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('FeatureFlagProvider — Admin Server Sync (Read-Only Client)', () {
    test('syncs remote flags from Control Center, caches offline, and enforces Pro gate', () async {
      SharedPreferences.setMockInitialValues({});
      final flags = FeatureFlagProvider(
        fetcher: (_) async => const BetaApiResponse(
          statusCode: 200,
          body: {
            'ok': true,
            'closedBetaUnlockAll': false,
            'flags': {
              'notificationAutoCapture': 'proOnly',
              'splitBillItemizedOcr': 'off',
              'socialShareCards': 'freeForAll',
            },
            'updatedAt': '2027-01-02T07:00:00.000Z',
          },
        ),
      );
      await flags.load();

      // Default Closed Beta unlocks Pro features before remote update
      expect(
        flags.isAllowed(
          RupopiFeature.notificationAutoCapture,
          accountTier: SubscriptionTier.free,
        ),
        isTrue,
      );

      // Admin flips flags in Web Control Center -> mobile pulls read-only snapshot
      final synced = await flags.refreshFromServer();
      expect(synced, isTrue);
      expect(flags.closedBetaUnlockAll, isFalse);

      final freeNotif = flags.access(
        RupopiFeature.notificationAutoCapture,
        accountTier: SubscriptionTier.free,
      );
      expect(freeNotif.isAllowed, isFalse);
      expect(freeNotif.isLockedByPro, isTrue);

      // Pro account keeps access to proOnly features
      expect(
        flags.isAllowed(
          RupopiFeature.notificationAutoCapture,
          accountTier: SubscriptionTier.pro,
        ),
        isTrue,
      );

      // Feature turned off by admin is hidden even for Pro
      expect(
        flags.isVisible(
          RupopiFeature.splitBillItemizedOcr,
          accountTier: SubscriptionTier.pro,
        ),
        isFalse,
      );

      // Core free features remain unlocked
      expect(
        flags.isAllowed(
          RupopiFeature.socialShareCards,
          accountTier: SubscriptionTier.free,
        ),
        isTrue,
      );

      // Cached flags persist offline on next app launch without server call
      final offlineInstance = FeatureFlagProvider(
        fetcher: (_) async =>
            const BetaApiResponse(statusCode: 503, body: {'ok': false}),
      );
      await offlineInstance.load();
      expect(offlineInstance.closedBetaUnlockAll, isFalse);
      expect(
        offlineInstance.isAllowed(
          RupopiFeature.notificationAutoCapture,
          accountTier: SubscriptionTier.free,
        ),
        isFalse,
      );
      expect(
        offlineInstance.isVisible(
          RupopiFeature.splitBillItemizedOcr,
          accountTier: SubscriptionTier.pro,
        ),
        isFalse,
      );
    });
  });

  group('BankNotificationParser (100% on-device + anti-OTP)', () {
    test('parses Indonesian bank & e-wallet expense and income accurately', () {
      final qris = BankNotificationParser.parse(
        packageName: 'com.bca.mybca.omni.android',
        notifTitle: 'Pembayaran QRIS Berhasil',
        notifBody:
            'Pembayaran QRIS di Kopi Kenangan sebesar Rp 28.000 berhasil.',
      );
      expect(qris, isNotNull);
      expect(qris!.type, TransactionType.expense);
      expect(qris.amount, 28000);
      expect(qris.categoryId, 'food');
      expect(qris.merchant, contains('Kopi Kenangan'));

      final income = BankNotificationParser.parse(
        packageName: 'id.bmri.livin',
        notifTitle: 'Transfer Masuk',
        notifBody:
            'Dana masuk sebesar Rp 1.500.000 dari PT Karya Bersama berhasil diterima.',
      );
      expect(income, isNotNull);
      expect(income!.type, TransactionType.income);
      expect(income.amount, 1500000);
      expect(income.categoryId, 'income');
    });

    test('strictly rejects OTP, PIN, promo, and non-allowlisted chat apps', () {
      expect(
        BankNotificationParser.parse(
          packageName: 'com.bca',
          notifTitle: 'Kode Verifikasi',
          notifBody:
              'Kode OTP 482910 untuk transaksi Rp 500.000. Jangan berikan ke siapa pun.',
        ),
        isNull,
      );
      expect(
        BankNotificationParser.parse(
          packageName: 'com.gojek.gopay',
          notifTitle: 'Promo Spesial',
          notifBody: 'Cashback hingga Rp 50.000 bayar pakai GoPay hari ini!',
        ),
        isNull,
      );
      expect(
        BankNotificationParser.parse(
          packageName: 'com.whatsapp',
          notifTitle: 'Budi',
          notifBody: 'Pembayaran makan di Warteg sebesar Rp 25.000 berhasil',
        ),
        isNull,
      );
    });
  });

  group('SharedWalletMonitorPrefs (Partner & Uang Saku Anak)', () {
    test('persists collaboration mode and allowance limit per wallet', () async {
      SharedPreferences.setMockInitialValues({});
      await SharedWalletMonitorPrefs.save(
        'sw_1',
        const SharedWalletMonitorConfig(
          mode: SharedWalletCollabMode.parentChild,
          weeklyAllowanceLimit: 250000,
          monitoredMemberName: 'Raka',
        ),
      );
      final loaded = await SharedWalletMonitorPrefs.load('sw_1');
      expect(loaded.mode, SharedWalletCollabMode.parentChild);
      expect(loaded.weeklyAllowanceLimit, 250000);
      expect(loaded.monitoredMemberName, 'Raka');
    });
  });

  group('User UI Cleanliness & Pro Feature Pages (360x780 zero overflow)', () {
    testWidgets('AccountPage never exposes admin Lab Feature Flag to users', (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final flags = FeatureFlagProvider();
      await flags.load();
      final auth = AuthProvider();
      final finance = FinanceProvider();
      await finance.initialize();
      final notifications = NotificationProvider();
      final appLock = AppLockProvider();
      final appearance = AppearanceProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider<FeatureFlagProvider>.value(value: flags),
            ChangeNotifierProvider<FinanceProvider>.value(value: finance),
            ChangeNotifierProvider<NotificationProvider>.value(
              value: notifications,
            ),
            ChangeNotifierProvider<AppLockProvider>.value(value: appLock),
            ChangeNotifierProvider<AppearanceProvider>.value(value: appearance),
          ],
          child: const MaterialApp(home: AccountPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Lab Feature Flag'), findsNothing);
      expect(find.text('Split Bill'), findsOneWidget);
      expect(find.text('Auto-Catat Notifikasi'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('NotificationAutoCapturePage simulates QRIS & records to FinanceProvider', (tester) async {
      SharedPreferences.setMockInitialValues({});
      const notifChannel = MethodChannel('rupopi/notification_capture');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(notifChannel, (call) async {
            if (call.method == 'getStatus') {
              return <String, Object>{
                'permissionGranted': true,
                'enabled': true,
                'allowlist': BankNotificationParser.allowlistPackages.toList(),
                'queueJson': '[]',
              };
            }
            return true;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(notifChannel, null);
      });
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final flags = FeatureFlagProvider();
      await flags.load();
      final auth = AuthProvider();
      final finance = FinanceProvider();
      await finance.initialize();
      final beforeCount = finance.transactions.length;

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider<FeatureFlagProvider>.value(value: flags),
            ChangeNotifierProvider<FinanceProvider>.value(value: finance),
          ],
          child: const MaterialApp(home: NotificationAutoCapturePage()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('QRIS BCA · Kopi Kenangan'));
      await tester.tap(find.text('QRIS BCA · Kopi Kenangan'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));

      expect(find.text('Catat Sekarang'), findsOneWidget);
      await tester.dragUntilVisible(
        find.text('Catat Sekarang'),
        find.byType(SingleChildScrollView).first,
        const Offset(0, 120),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Catat Sekarang'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));

      expect(finance.transactions.length, beforeCount + 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('SplitBillPage opens create sheet and saves balanced split bill', (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final flags = FeatureFlagProvider();
      await flags.load();
      final auth = AuthProvider();
      final finance = FinanceProvider();
      await finance.initialize();
      final split = SplitBillProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider<FeatureFlagProvider>.value(value: flags),
            ChangeNotifierProvider<FinanceProvider>.value(value: finance),
            ChangeNotifierProvider<SplitBillProvider>.value(value: split),
          ],
          child: const MaterialApp(home: SplitBillPage()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Buat Patungan Baru'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Simpan Patungan'));
      await tester.tap(find.text('Simpan Patungan'));
      await tester.pumpAndSettle();

      expect(split.bills.length, 1);
      expect(find.text('Makan Bareng'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
