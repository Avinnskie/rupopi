import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuflow/src/components/organisms/balance_scan_page.dart';
import 'package:sakuflow/src/components/organisms/wallet_balance_fields.dart';
import 'package:sakuflow/src/data/wallet_preset.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/balance_screenshot_parser.dart';
import 'package:sakuflow/src/lib/price_screenshot_parser.dart';
import 'package:sakuflow/src/lib/product_analytics.dart';

import 'support/balance_screens.dart';

void main() {
  /// Baris berurutan dari atas ke bawah, tingginya boleh ditentukan.
  BalanceReading read(List<(String, double)> lines) {
    var top = 0.0;
    return BalanceScreenshotParser.parse([
      for (final (text, height) in lines)
        ScreenshotLine(text: text, top: (top += height + 14), height: height),
    ]);
  }

  group('membaca saldo', () {
    test('angka di bawah tulisan saldo dipakai, riwayatnya tidak', () {
      final result = read([
        ('BCA mobile', 40),
        ('Saldo aktif', 26),
        ('Rp 4.250.000', 52),
        ('Transfer ke Rina', 30),
        ('-Rp 75.000', 30),
      ]);
      expect(result.candidates, [4250000]);
      expect(result.isSure, isTrue);
      expect(result.preset, WalletPreset.bca);
    });

    test('sen di belakang koma dibuang', () {
      expect(read([('Total saldo', 26), ('IDR 1,250,000.00', 50)]).candidates, [
        1250000,
      ]);
      expect(read([('Saldo', 26), ('Rp1.250.000,00', 50)]).candidates, [
        1250000,
      ]);
    });

    test('saldo nol tetap terbaca sebagai nol', () {
      final result = read([('Saldo', 26), ('Rp 0', 50)]);
      expect(result.candidates, [0]);
      expect(result.isHidden, isFalse);
    });

    test('saldo yang disembunyikan tidak dikira nol', () {
      for (final masked in ['Rp ••••••', 'Rp 0000000', 'Rp ******']) {
        final result = read([('Saldo', 26), (masked, 50)]);
        expect(result.isHidden, isTrue, reason: masked);
        expect(result.isSure, isFalse, reason: masked);
        expect(result.candidates, isEmpty, reason: masked);
      }
    });

    test('nomor rekening, nomor HP, jam, dan tanggal bukan saldo', () {
      final result = read([
        ('10.45', 24),
        ('No. Rekening 1234567890', 26),
        ('0812 3456 7890', 26),
        ('28 Des 2026', 24),
      ]);
      expect(result.candidates, isEmpty);
    });

    test('tanpa tulisan saldo hanya diusulkan, tidak dianggap pasti', () {
      final result = read([('GoPay', 40), ('Rp 185.500', 52)]);
      expect(result.candidates, [185500]);
      expect(result.isSure, isFalse);
      expect(result.preset, WalletPreset.gopay);
    });

    test('gambar tanpa teks tidak menghasilkan apa pun', () {
      final result = BalanceScreenshotParser.parse(const []);
      expect(result.candidates, isEmpty);
      expect(result.preset, isNull);
    });

    test(
      '30 screenshot sintetis: yang ditandai yakin tidak ada yang salah',
      () {
        var light = (right: 0, all: 0);
        var dark = (right: 0, all: 0);
        for (final (i, screen) in balanceScreens.indexed) {
          final result = BalanceScreenshotParser.parse(linesOf(screen));
          expect(result.preset?.name, screen.app, reason: 'gambar $i');
          if (screen.kind == 'sembunyi') {
            expect(result.isSure, isFalse, reason: 'gambar $i');
            continue;
          }
          final isRight = result.candidates.firstOrNull == screen.balance;
          expect(result.isSure && !isRight, isFalse, reason: 'gambar $i');
          final add = isRight ? 1 : 0;
          screen.isDark
              ? dark = (right: dark.right + add, all: dark.all + 1)
              : light = (right: light.right + add, all: light.all + 1);
        }
        // Patokan supaya tidak mundur, bukan janji ketepatan. Pada tampilan
        // gelap, angkanya sering memang tidak terlihat oleh Tesseract.
        expect(light, (right: 16, all: 16));
        expect(dark.all, 13);
        expect(dark.right, greaterThanOrEqualTo(6));
      },
    );
  });

  test('dompet hanya dikenali dari nama yang benar-benar sama', () {
    expect(WalletPreset.mentionedIn('BCA Gaji'), WalletPreset.bca);
    expect(WalletPreset.mentionedIn('Tabungan Mandiri'), WalletPreset.mandiri);
    expect(WalletPreset.mentionedIn('Dana Darurat'), isNull);
    expect(WalletPreset.mentionedIn('OVOX'), isNull);
  });

  group('halaman baca screenshot', () {
    final events = <ProductEvent>[];

    setUp(() {
      events.clear();
      ProductAnalytics.instance
        ..sink = events.add
        ..hasConsent = true;
    });
    tearDown(
      () => ProductAnalytics.instance
        ..sink = null
        ..hasConsent = false,
    );

    const color = Color(0xFF41CAFA);
    const entries = [
      BalanceEntry(
        id: 'bca',
        name: 'BCA',
        color: color,
        preset: WalletPreset.bca,
      ),
      BalanceEntry(
        id: 'bca2',
        name: 'BCA Istri',
        color: color,
        preset: WalletPreset.bca,
      ),
      BalanceEntry(
        id: 'gopay',
        name: 'GoPay',
        color: color,
        preset: WalletPreset.gopay,
      ),
    ];

    Future<ValueNotifier<Map<String, double>?>> openPage(
      WidgetTester tester,
      Future<List<BalanceReading>> Function() reader,
    ) async {
      tester.view.physicalSize = const Size(320, 568) * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final result = ValueNotifier<Map<String, double>?>(null);
      await tester.pumpWidget(
        MaterialApp(
          theme: SakuTheme.buildTheme(),
          home: Scaffold(
            body: BalanceScanButton(
              entries: entries,
              onRead: (balances) => result.value = balances,
              readScreenshots: reader,
            ),
          ),
        ),
      );
      await tester.tap(find.text('Baca dari screenshot'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('Pilih screenshot'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      return result;
    }

    Future<void> choose(WidgetTester tester, Finder what) async {
      await tester.ensureVisible(what);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(what);
      await tester.pump(const Duration(milliseconds: 300));
    }

    testWidgets(
      'beberapa screenshot sekaligus, baru dipakai setelah dipastikan',
      (tester) async {
        final result = await openPage(
          tester,
          () async => const [
            BalanceReading(
              candidates: [185500],
              isSure: true,
              preset: WalletPreset.gopay,
            ),
            BalanceReading(
              candidates: [4250000, 50000],
              preset: WalletPreset.bca,
            ),
          ],
        );

        // GoPay hanya satu, jadi langsung dipasangkan. BCA ada dua, jadi
        // pemiliknya yang memilih, dan angkanya belum diisi karena belum yakin.
        expect(find.text('Sudah kucek, pakai 1 saldo'), findsOneWidget);
        expect(result.value, isNull);

        await choose(tester, find.text('Rp 4.250.000'));
        expect(find.text('Sudah kucek, pakai 1 saldo'), findsOneWidget);
        await choose(tester, find.text('BCA Istri').last);
        await tester.tap(find.text('Sudah kucek, pakai 2 saldo'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        expect(result.value, {'gopay': 185500, 'bca2': 4250000});
        expect(events.single.params, {
          'outcome': 'confirmed',
          'image_count': 2,
          'read_count': 2,
        });
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('angka yang salah baca bisa dibetulkan', (tester) async {
      final result = await openPage(
        tester,
        () async => const [
          BalanceReading(
            candidates: [3300],
            isSure: true,
            preset: WalletPreset.gopay,
          ),
        ],
      );
      await tester.enterText(find.byType(TextField), '8300');
      await tester.pump();
      await tester.tap(find.text('Sudah kucek, pakai 1 saldo'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(result.value, {'gopay': 8300});
      expect(events.single.params['outcome'], 'corrected');
    });

    testWidgets('tidak terbaca sama sekali: tetap bisa diketik sendiri', (
      tester,
    ) async {
      final result = await openPage(
        tester,
        () async => const [BalanceReading()],
      );
      expect(
        find.text('Angkanya belum terbaca. Ketik saja di sini.'),
        findsOne,
      );
      expect(find.text('Pilih dompet dan angkanya dulu'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '0');
      await tester.pump();
      await choose(tester, find.text('GoPay'));
      await tester.tap(find.text('Sudah kucek, pakai 1 saldo'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(result.value, {'gopay': 0});
    });

    testWidgets('gagal membaca atau batal memilih tidak mengubah apa pun', (
      tester,
    ) async {
      var isBroken = true;
      final result = await openPage(tester, () async {
        if (isBroken) throw StateError('rusak');
        return const [];
      });
      expect(find.text('Screenshot belum bisa dibuka'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      isBroken = false;
      await tester.tap(find.text('Pilih screenshot'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Pilih screenshot'), findsOneWidget);
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(result.value, isNull);
      expect(events, isEmpty);
      expect(tester.takeException(), isNull);
    });
  });
}
