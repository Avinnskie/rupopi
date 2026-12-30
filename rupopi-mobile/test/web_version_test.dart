import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/firebase_options.dart';
import 'package:sakuflow/main.dart';
import 'package:sakuflow/src/app/connection_needed_app.dart';
import 'package:sakuflow/src/components/organisms/floating_nav_dock.dart';
import 'package:sakuflow/src/components/organisms/transaction_calculator_page.dart';
import 'package:sakuflow/src/components/providers/index.dart';
import 'package:sakuflow/src/components/templates/index.dart';
import 'package:sakuflow/src/lib/app_platform.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Versi web menyembunyikan fitur yang hanya ada di aplikasi HP.
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppPlatform.debugIsWeb = true;
  });
  tearDown(() => AppPlatform.debugIsWeb = null);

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
    expect(find.textContaining('foto'), findsNothing);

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

  testWidgets('tombol tengah mencatat, dan Profil tanpa fitur HP', (
    tester,
  ) async {
    usePhone(tester);
    await tester.pumpWidget(const RupopiApp());
    await tester.pumpAndSettle();

    Finder dock(String label) => find.descendant(
      of: find.byType(FloatingNavDock),
      matching: find.byTooltip(label),
    );
    expect(dock('Scan AI'), findsNothing);
    await tester.tap(dock('Catat'));
    await settle(tester);
    expect(find.byType(TransactionCalculatorPage), findsOneWidget);
    await tester.tap(find.byTooltip('Kembali'));
    await settle(tester);
    expect(find.byType(TransactionCalculatorPage), findsNothing);

    await tester.tap(dock('Profil'));
    await tester.pumpAndSettle();
    expect(find.text('Tampilan', skipOffstage: false), findsOneWidget);
    expect(find.text('Widget Homescreen', skipOffstage: false), findsNothing);
    expect(
      find.text('Notifikasi & Pengingat', skipOffstage: false),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('barang yang jadi dibeli sudah terisi saat dicatat', (
    tester,
  ) async {
    usePhone(tester);
    final finance = FinanceProvider();
    await finance.initialize();
    await tester.pumpWidget(
      ChangeNotifierProvider<FinanceProvider>.value(
        value: finance,
        child: const MaterialApp(
          home: TransactionCalculatorPage(
            draft: ScannerPrefillDraft(
              title: 'Sepatu lari',
              categoryId: 'shopping',
              expectedPrice: 250000,
            ),
          ),
        ),
      ),
    );
    await settle(tester);
    expect(find.text('Sepatu lari'), findsOneWidget);
    expect(find.textContaining('250.000'), findsWidgets);
    expect(tester.takeException(), isNull);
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
}
