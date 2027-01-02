import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuflow/firebase_options.dart';
import 'package:sakuflow/main.dart';
import 'package:sakuflow/src/app/connection_needed_app.dart';
import 'package:sakuflow/src/components/organisms/floating_nav_dock.dart';
import 'package:sakuflow/src/components/organisms/receipt_review_view.dart';
import 'package:sakuflow/src/components/templates/index.dart';
import 'package:sakuflow/src/lib/app_platform.dart';
import 'package:sakuflow/src/lib/receipt_layout.dart';
import 'package:sakuflow/src/lib/receipt_parser.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Versi web menyembunyikan fitur yang hanya ada di aplikasi HP.
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppPlatform.debugIsWeb = true;
  });
  tearDown(() {
    AppPlatform.debugIsWeb = null;
    AppPlatform.debugWebDevice = null;
    AppPlatform.debugCanInstall = null;
  });

  void usePhone(WidgetTester tester) {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  /// Halaman mencatat punya animasi yang tidak pernah berhenti.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
  }

  test('memakai proyek Firebase yang sama dengan aplikasi HP', () {
    const web = DefaultFirebaseOptions.web;
    expect(web.projectId, DefaultFirebaseOptions.android.projectId);
    expect(web.appId, contains(':web:'));
    expect(web.authDomain, isNotEmpty);
  });

  group('alamat versi web', () {
    const old = 'sakuflow-42219.firebaseapp.com';

    test('di alamat resmi, login Google memakai alamat itu juga', () {
      final live = DefaultFirebaseOptions.webAt('app.rupopi.com');
      expect(live.authDomain, 'app.rupopi.com');
      expect(DefaultFirebaseOptions.isAuthHost('app.rupopi.com'), isTrue);
      // Akun dan catatannya tetap di proyek yang sama.
      expect(
        live.copyWith(authDomain: old),
        DefaultFirebaseOptions.web.copyWith(authDomain: old),
      );
    });

    test('di komputer pengembang dan alamat lain tidak berubah', () {
      for (final host in [
        'localhost',
        'sakuflow-42219.web.app',
        'www.rupopi.com',
        'app.rupopi.com.contoh.id',
        '',
      ]) {
        expect(DefaultFirebaseOptions.webAt(host).authDomain, old);
        expect(DefaultFirebaseOptions.isAuthHost(host), isFalse, reason: host);
      }
      expect(DefaultFirebaseOptions.isAuthHost(old), isTrue);
    });

    test('aplikasi Android dan iPhone tidak ikut memakai alamat web', () {
      expect(DefaultFirebaseOptions.android.authDomain, isNull);
      expect(DefaultFirebaseOptions.ios.authDomain, isNull);
    });

    test('halaman pembuka hanya menyebut alamat baru', () {
      final page = File('web/index.html').readAsStringSync();
      final shown = page.substring(
        page.indexOf('<body>'),
        page.indexOf('<script>', page.indexOf('<body>')),
      );
      expect(shown, contains(DefaultFirebaseOptions.webDomain));
      expect(shown, isNot(contains('sakuflow-42219')));
      expect(page, contains("'https://${DefaultFirebaseOptions.webDomain}'"));
      expect(page, contains('camera.js'));
      expect(File('web/camera.js').existsSync(), isTrue);
    });
  });

  testWidgets('masuk dengan email atau Google, tanpa mode tamu', (
    tester,
  ) async {
    usePhone(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: AuthTemplate(
          isLoading: false,
          isFirebaseReady: true,
          onGoogleSignIn: () async {},
          onEmailSignIn: (_, _) async {},
          onEmailSignUp: (_, _, _, _) async {},
          onSendPasswordReset: (_) async => true,
          onClearMessages: () {},
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 1600));
    expect(find.text('Coba dulu tanpa akun'), findsNothing);

    await tester.tap(find.text('Sudah punya akun? Masuk'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Masuk ke Rupopi'), findsOneWidget);
    expect(find.text('Lanjutkan dengan Google'), findsOneWidget);
    expect(find.text('Lanjutkan dengan Apple'), findsNothing);
    expect(find.text('Mode Tamu'), findsNothing);
    expect(find.byTooltip('Ganti ke mode gelap'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tema bisa diganti sebelum masuk', (tester) async {
    usePhone(tester);
    var toggles = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: AuthTemplate(
          isLoading: false,
          isFirebaseReady: true,
          onEmailSignIn: (_, _) async {},
          onEmailSignUp: (_, _, _, _) async {},
          onSendPasswordReset: (_) async => true,
          onToggleAppearance: () => toggles++,
          onClearMessages: () {},
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.tap(find.byTooltip('Ganti ke mode gelap'));
    expect(toggles, 1);

    await tester.tap(find.text('Sudah punya akun? Masuk'));
    await settle(tester);
    await tester.tap(find.byTooltip('Ganti ke mode gelap'));
    expect(toggles, 2);
    expect(tester.takeException(), isNull);
    await settle(tester);
  });

  testWidgets('tombol tengah memindai struk dari kamera atau galeri', (
    tester,
  ) async {
    usePhone(tester);
    await tester.pumpWidget(const RupopiApp());
    await tester.pumpAndSettle();

    await tester.tap(
      find.descendant(
        of: find.byType(FloatingNavDock),
        matching: find.byTooltip('Scan AI'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Foto strukmu'), findsOneWidget);
    expect(find.text('Ambil Foto'), findsOneWidget);
    expect(find.text('Pilih Galeri'), findsOneWidget);
    expect(find.text('Kamera Tidak Tersedia'), findsNothing);
    expect(find.byTooltip('Nyalakan lampu kilat'), findsNothing);

    await tester.tap(find.text('Input Manual'));
    await settle(tester);
    expect(find.byType(ReceiptReviewView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Profil tanpa fitur HP, dengan pilihan memasang', (tester) async {
    usePhone(tester);
    AppPlatform.debugCanInstall = true;
    await tester.pumpWidget(const RupopiApp());
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(FloatingNavDock),
        matching: find.byTooltip('Profil'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Pasang di HP', skipOffstage: false), findsOneWidget);
    expect(find.text('Tampilan', skipOffstage: false), findsOneWidget);
    expect(find.text('Widget Homescreen', skipOffstage: false), findsNothing);
    expect(
      find.text('Notifikasi & Pengingat', skipOffstage: false),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('yang sudah dipasang tidak ditawari memasang', (tester) async {
    usePhone(tester);
    AppPlatform.debugCanInstall = false;
    await tester.pumpWidget(const RupopiApp());
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(FloatingNavDock),
        matching: find.byTooltip('Profil'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tampilan', skipOffstage: false), findsOneWidget);
    expect(find.text('Pasang di HP', skipOffstage: false), findsNothing);
  });

  // Isi berkasnya hasil baca `web/ocr/receipt_ocr.js` di Chrome, dari foto
  // struk tiruan toko karangan.
  group('struk yang dibaca di browser', () {
    List<List<ReceiptRow>> readings(String name) => [
      for (final json
          in (jsonDecode(
                    File('test/fixtures/web_receipts.json').readAsStringSync(),
                  )
                  as Map<String, dynamic>)[name]
              as List)
        ReceiptLayout.rows(OcrPiece.decode(jsonEncode(json))),
    ];

    test('nama barang dan harganya menyatu di satu baris', () {
      final rows = readings('swalayan_miring').first.map((r) => r.text);
      expect(rows, contains('INDOMIE GORENG 5 PCS  15.500'));
      expect(rows, contains('TOTAL  100.900'));
    });

    for (final (name, total) in [
      ('swalayan_miring', 100900.0),
      ('kafe_gelap', 83600.0),
      ('kafe_miring', 83600.0),
      ('apotek_pudar', 80000.0),
      ('warung_bagus', 25000.0),
    ]) {
      test('$name: total dan rinciannya terbaca', () {
        final result = ReceiptParser.parseReadings(
          readings(name),
          now: DateTime(2026, 12, 31, 18),
        );
        expect(result.totalAmount, total);
        expect(result.items, isNotEmpty);
      });
    }

    test('bukti bayar dari layar bermode gelap', () {
      final result = ReceiptParser.parseReadings(readings('layar_gelap'));
      expect(result.totalAmount, 45500);
    });
  });

  testWidgets('tanpa sambungan tidak membuka contoh data', (tester) async {
    var retries = 0;
    await tester.pumpWidget(ConnectionNeededApp(onRetry: () => retries++));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('butuh internet'), findsOneWidget);
    await tester.tap(find.text('Coba Lagi'));
    expect(retries, 1);
    await tester.pump(const Duration(milliseconds: 600));
  });

  group('deteksi perangkat web', () {
    test('membedakan iPhone, iPad, Android, dan komputer desktop', () {
      final iphone = WebDeviceInfo.detect(
        userAgent:
            'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 Mobile/15E148 Safari/604.1',
        platform: 'iPhone',
        maxTouchPoints: 5,
      );
      expect(iphone.kind, WebDeviceKind.ios);
      expect(iphone.label, 'iPhone');
      expect(iphone.isDesktop, isFalse);
      expect(iphone.isMobile, isTrue);

      final ipad = WebDeviceInfo.detect(
        userAgent:
            'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 Safari/605.1.15',
        platform: 'MacIntel',
        maxTouchPoints: 5,
      );
      expect(ipad.kind, WebDeviceKind.ios);
      expect(ipad.label, 'iPad');
      expect(ipad.isDesktop, isFalse);

      final android = WebDeviceInfo.detect(
        userAgent:
            'Mozilla/5.0 (Linux; Android 15; Pixel 9) AppleWebKit/537.36 Chrome/130.0.0.0 Mobile Safari/537.36',
        platform: 'Linux armv8l',
        maxTouchPoints: 5,
      );
      expect(android.kind, WebDeviceKind.android);
      expect(android.label, 'Android');
      expect(android.isDesktop, isFalse);

      final mac = WebDeviceInfo.detect(
        userAgent:
            'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 Chrome/130.0.0.0 Safari/537.36',
        platform: 'MacIntel',
        maxTouchPoints: 0,
      );
      expect(mac.kind, WebDeviceKind.desktop);
      expect(mac.label, 'macOS');
      expect(mac.isDesktop, isTrue);

      final windows = WebDeviceInfo.detect(
        userAgent:
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/130.0.0.0 Safari/537.36',
        platform: 'Win32',
      );
      expect(windows.kind, WebDeviceKind.desktop);
      expect(windows.label, 'Windows');
      expect(windows.isDesktop, isTrue);

      final linux = WebDeviceInfo.detect(
        userAgent:
            'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 Chrome/130.0.0.0 Safari/537.36',
        platform: 'Linux x86_64',
      );
      expect(linux.kind, WebDeviceKind.desktop);
      expect(linux.label, 'Linux');
      expect(linux.isDesktop, isTrue);

      final chromebook = WebDeviceInfo.detect(
        userAgent:
            'Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebKit/537.36 Chrome/130.0.0.0 Safari/537.36',
      );
      expect(chromebook.kind, WebDeviceKind.desktop);
      expect(chromebook.label, 'Chromebook');
      expect(chromebook.isDesktop, isTrue);
    });

    testWidgets('menampilkan peringatan desktop dan bisa ditutup', (
      tester,
    ) async {
      usePhone(tester);
      AppPlatform.debugWebDevice = const WebDeviceInfo(
        kind: WebDeviceKind.desktop,
        label: 'macOS',
      );

      await tester.pumpWidget(const RupopiApp());
      await tester.pumpAndSettle();

      expect(find.textContaining('komputer (macOS)'), findsOneWidget);
      await tester.tap(find.byKey(const Key('desktop_notice_close')));
      await tester.pumpAndSettle();
      expect(find.textContaining('komputer (macOS)'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tidak menampilkan peringatan desktop saat dibuka di iPhone', (
      tester,
    ) async {
      usePhone(tester);
      AppPlatform.debugWebDevice = const WebDeviceInfo(
        kind: WebDeviceKind.ios,
        label: 'iPhone',
      );

      await tester.pumpWidget(const RupopiApp());
      await tester.pumpAndSettle();

      expect(find.textContaining('di komputer'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
