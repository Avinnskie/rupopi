import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuflow/src/components/providers/beta_access_provider.dart';
import 'package:sakuflow/src/components/templates/beta_access_gate_template.dart';
import 'package:sakuflow/src/lib/app_platform.dart';
import 'package:sakuflow/src/lib/auth_validators.dart';
import 'package:sakuflow/src/lib/pin_secret.dart';
import 'package:sakuflow/src/lib/product_analytics.dart';
import 'package:sakuflow/src/lib/rive_runtime_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_firebase.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ProductAnalytics.instance.sink = null;
    ProductAnalytics.instance.hasConsent = false;
  });

  tearDown(() {
    AppPlatform.debugIsWeb = null;
    AppPlatform.debugWebDevice = null;
    ProductAnalytics.instance.sink = null;
    ProductAnalytics.instance.hasConsent = false;
  });

  group('Phase 2 — Rive magic header guard (mencegah Bad header dari HTML)', () {
    test('menolak HTML /index.html hasil SPA rewrite Firebase Hosting', () {
      const html = '<!DOCTYPE html><html lang="id"><head><title>Rupopi</title></head></html>';
      final bytes = Uint8List.fromList(html.codeUnits);
      expect(
        RiveRuntimeService.hasValidRiveHeader(ByteData.sublistView(bytes)),
        isFalse,
      );
    });

    test('menolak berkas terlalu pendek dan menerima header biner RIVE valid', () {
      final tiny = Uint8List.fromList([0x52, 0x49, 0x56, 0x45]);
      expect(
        RiveRuntimeService.hasValidRiveHeader(ByteData.sublistView(tiny)),
        isFalse,
      );

      final valid = Uint8List(32);
      valid[0] = 0x52; // R
      valid[1] = 0x49; // I
      valid[2] = 0x56; // V
      valid[3] = 0x45; // E
      expect(
        RiveRuntimeService.hasValidRiveHeader(ByteData.sublistView(valid)),
        isTrue,
      );
    });
  });

  group('Phase 4 — PinSecret & AuthValidators hardening', () {
    test('PIN baru memakai 100.000 iterasi dan PIN lama 20.000 iterasi tetap kompatibel', () {
      final modern = PinSecret.create('839204');
      expect(modern.iterations, 100000);
      expect(modern.matches('839204'), isTrue);
      expect(modern.matches('839205'), isFalse);

      final legacy = PinSecret.create('839204', iterations: 20000);
      final decoded = PinSecret.decode(legacy.encode());
      expect(decoded, isNotNull);
      expect(decoded!.iterations, 20000);
      expect(decoded.matches('839204'), isTrue);
    });

    test('error auth tidak dikenal tidak membocorkan pesan mentah SDK', () {
      final msg = AuthValidators.mapFirebaseAuthError(
        'internal-error',
        fallback: 'RAW_SECRET_INTERNAL_STACK_123',
      );
      expect(msg, isNot(contains('RAW_SECRET_INTERNAL_STACK_123')));
      expect(msg, isNot(contains('internal-error')));
    });
  });

  group('Phase 5 — ProductAnalytics privacy allowlist & consent', () {
    test('membuang seluruh properti sensitif dan teks bebas', () {
      final sanitized = ProductAnalytics.sanitizeParams({
        'method': 'receipt',
        'outcome': 'success',
        'wallet_count': 3,
        'amount': 500000,
        'balance': 12000000,
        'description': 'Beli kopi di toko',
        'email': 'avi@example.com',
        'uid': 'firebase_uid_123',
        'ocr_text': 'TOTAL Rp 50.000',
        'transcript': 'beli makan siang lima puluh ribu',
        'pin': '839204',
        'feature': 'free text with spaces should drop',
      });

      expect(sanitized, equals({
        'method': 'receipt',
        'outcome': 'success',
        'wallet_count': 3,
      }));
    });

    test('hanya mengirim event saat consent aktif dan memisahkan platform', () {
      final captured = <ProductEvent>[];
      ProductAnalytics.instance.sink = captured.add;

      ProductAnalytics.instance.hasConsent = false;
      ProductAnalytics.instance.log(
        ProductEvent.transactionCreated(method: RecordingMethod.manual),
      );
      expect(captured, isEmpty);

      ProductAnalytics.instance.hasConsent = true;
      ProductAnalytics.instance.log(
        ProductEvent.transactionCreated(method: RecordingMethod.receipt),
      );
      expect(captured.length, 1);
      expect(captured.first.name, 'transaction_created');
      expect(captured.first.params['method'], 'receipt');

      AppPlatform.debugIsWeb = true;
      AppPlatform.debugWebDevice = const WebDeviceInfo(
        kind: WebDeviceKind.ios,
        label: 'iPhone',
      );
      expect(ProductAnalytics.detectPlatformTag(), 'pwa_ios');

      AppPlatform.debugWebDevice = const WebDeviceInfo(
        kind: WebDeviceKind.android,
        label: 'Android',
      );
      expect(ProductAnalytics.detectPlatformTag(), 'pwa_android');
    });
  });

  group('Phase 1 — BetaAccessGateTemplate UI states', () {
    testWidgets('menampilkan input kode undangan pada status unapproved', (
      tester,
    ) async {
      String? submittedCode;
      bool? submittedConsent;
      await tester.pumpWidget(
        MaterialApp(
          home: BetaAccessGateTemplate(
            status: BetaAccessStatus.unapproved,
            email: 'peserta@contoh.test',
            isBusy: false,
            onRedeemCode: (code, consent) async {
              submittedCode = code;
              submittedConsent = consent;
            },
            onTransferDevice: () async {},
            onRetryCheck: () async {},
            onSignOut: () async {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Akses khusus peserta beta'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'INVITE_TOKEN_TEST');
      await tester.tap(find.text('Aktifkan Undangan'));
      await tester.pump();
      expect(submittedCode, 'INVITE_TOKEN_TEST');
      expect(submittedConsent, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('status revoked tetap menyediakan jalur penghapusan akun', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: BetaAccessGateTemplate(
            status: BetaAccessStatus.revoked,
            email: 'peserta@contoh.test',
            isBusy: false,
            onRedeemCode: (_, _) async {},
            onTransferDevice: () async {},
            onRetryCheck: () async {},
            onSignOut: () async {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Akses beta dicabut'), findsOneWidget);
      expect(find.textContaining('www.rupopi.com/hapus-akun'), findsOneWidget);
      expect(find.text('Salin Tautan Penghapusan Data'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('status deviceMismatch menawarkan pemindahan perangkat sah', (
      tester,
    ) async {
      var transferred = false;
      await tester.pumpWidget(
        MaterialApp(
          home: BetaAccessGateTemplate(
            status: BetaAccessStatus.deviceMismatch,
            email: 'peserta@contoh.test',
            isBusy: false,
            onRedeemCode: (_, _) async {},
            onTransferDevice: () async => transferred = true,
            onRetryCheck: () async {},
            onSignOut: () async {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Akun aktif di perangkat lain'), findsOneWidget);
      await tester.tap(find.text('Pindahkan Akses ke Perangkat Ini'));
      await tester.pump();
      expect(transferred, isTrue);
      expect(tester.takeException(), isNull);
    });
  });

  group('Phase 1 — BetaAccessProvider kompatibilitas pra-beta & fail-closed', () {
    test('server pra-beta (tolak beta_access namun izinkan users/{uid}) -> notRequired', () async {
      final cloud = FakeCloud()
        ..rejects = (path, _) => path.startsWith('beta_access/');
      final phone = await cloud.newPhone();
      final cred = await phone.auth.createUserWithEmailAndPassword(
        email: 'kiyaone03@gmail.com',
        password: 'Password123!',
      );

      final beta = BetaAccessProvider(
        firestore: phone.firestore,
        auth: phone.auth,
      );
      await beta.syncForUser(cred.user, isFirebaseReady: true);

      expect(beta.status, BetaAccessStatus.notRequired);
      expect(beta.isAllowed, isTrue);
      expect(beta.errorMessage, isNull);
    });

    test('mode ketat (requireBetaGate: true) tetap fail-closed pada server pra-beta', () async {
      final cloud = FakeCloud()
        ..rejects = (path, _) => path.startsWith('beta_access/');
      final phone = await cloud.newPhone();
      final cred = await phone.auth.createUserWithEmailAndPassword(
        email: 'kiyaone03@gmail.com',
        password: 'Password123!',
      );

      final beta = BetaAccessProvider(
        firestore: phone.firestore,
        auth: phone.auth,
        requireBetaGate: true,
      );
      await beta.syncForUser(cred.user, isFirebaseReady: true);

      expect(beta.status, BetaAccessStatus.networkError);
      expect(beta.isAllowed, isFalse);
      expect(beta.errorMessage, contains('Server menolak'));
    });

    test('server menolak beta_access DAN users/{uid} -> tetap fail-closed', () async {
      final cloud = FakeCloud()..rejects = (_, _) => true;
      final phone = await cloud.newPhone();
      final cred = await phone.auth.createUserWithEmailAndPassword(
        email: 'locked@contoh.test',
        password: 'Password123!',
      );

      final beta = BetaAccessProvider(
        firestore: phone.firestore,
        auth: phone.auth,
      );
      await beta.syncForUser(cred.user, isFirebaseReady: true);

      expect(beta.status, BetaAccessStatus.networkError);
      expect(beta.isAllowed, isFalse);
    });

    test('rules beta aktif: akun tanpa dokumen beta_access -> unapproved', () async {
      final cloud = FakeCloud();
      final phone = await cloud.newPhone();
      final cred = await phone.auth.createUserWithEmailAndPassword(
        email: 'baru@contoh.test',
        password: 'Password123!',
      );

      final beta = BetaAccessProvider(
        firestore: phone.firestore,
        auth: phone.auth,
      );
      await beta.syncForUser(cred.user, isFirebaseReady: true);

      expect(beta.status, BetaAccessStatus.unapproved);
      expect(beta.isAllowed, isFalse);
    });

    test('rules beta aktif: akun internalDev aktif -> active, akun revoked -> revoked', () async {
      final cloud = FakeCloud();
      final phone = await cloud.newPhone();
      final cred = await phone.auth.createUserWithEmailAndPassword(
        email: 'dev@contoh.test',
        password: 'Password123!',
      );
      final uid = cred.user!.uid;
      cloud.docs['beta_access/$uid'] = {
        'status': 'active',
        'cohort': 'internal_dev',
        'internalDev': true,
      };

      final beta = BetaAccessProvider(
        firestore: phone.firestore,
        auth: phone.auth,
      );
      await beta.syncForUser(cred.user, isFirebaseReady: true);
      expect(beta.status, BetaAccessStatus.active);
      expect(beta.isAllowed, isTrue);

      cloud.docs['beta_access/$uid'] = {'status': 'revoked'};
      await beta.syncForUser(cred.user, isFirebaseReady: true, force: true);
      expect(beta.status, BetaAccessStatus.revoked);
      expect(beta.isAllowed, isFalse);
    });

    test('offline tanpa grace tetap fail-closed ke networkError', () async {
      final cloud = FakeCloud();
      final phone = await cloud.newPhone();
      final cred = await phone.auth.createUserWithEmailAndPassword(
        email: 'offline@contoh.test',
        password: 'Password123!',
      );
      phone.goOffline();

      final beta = BetaAccessProvider(
        firestore: phone.firestore,
        auth: phone.auth,
      );
      await beta.syncForUser(cred.user, isFirebaseReady: true);

      expect(beta.status, BetaAccessStatus.networkError);
      expect(beta.isAllowed, isFalse);
    });
  });
}
