import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/components/molecules/purchase_verdict_card.dart';
import 'package:sakuflow/src/components/organisms/share_verdict_sheet.dart';
import 'package:sakuflow/src/components/organisms/try_first_simulator_sheet.dart';
import 'package:sakuflow/src/components/providers/finance_provider.dart';
import 'package:sakuflow/src/data/wallet_model.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/finance_planner_engine.dart';
import 'package:sakuflow/src/lib/price_screenshot_parser.dart';
import 'package:sakuflow/src/lib/purchase_verdict.dart';
import 'package:sakuflow/src/lib/verdict_share_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

PurchaseAdvice _advise(double safe, double price, {int days = 12}) =>
    PurchaseAdvice.from(
      simulation: FinancePlannerEngine.simulatePurchase(
        safeToSpend: safe,
        itemPrice: price,
      ),
      daysUntilAllowance: days,
      itemTitle: 'Sepatu lari',
    );

ScreenshotLine _line(String text, double top, [double height = 30]) =>
    ScreenshotLine(text: text, top: top, height: height);

void main() {
  group('PurchaseAdvice', () {
    test('memilih putusan dari sisa aman dan harga', () {
      expect(_advise(2020000, 28000).verdict, PurchaseVerdict.boleh);
      expect(_advise(2020000, 1010000).verdict, PurchaseVerdict.boleh);
      expect(_advise(2020000, 1010001).verdict, PurchaseVerdict.pikirLagi);
      expect(_advise(2020000, 2020000).verdict, PurchaseVerdict.pikirLagi);
      expect(_advise(2020000, 2450000).verdict, PurchaseVerdict.cariMurah);
      expect(_advise(2020000, 24999000).verdict, PurchaseVerdict.tunggu);
    });

    test('tidak menawarkan versi murah saat sisa aman habis', () {
      for (final safe in [0.0, -350000.0, 9000.0]) {
        final advice = _advise(safe, 120000);
        expect(advice.verdict, PurchaseVerdict.tunggu);
        expect(advice.suggestedPrice, 0);
        expect(advice.remainingPerDay, 0);
      }
    });

    test('membagi sisa per hari dan aman untuk nol hari', () {
      expect(_advise(1300000, 100000).remainingPerDay, 100000);
      expect(_advise(1300000, 100000, days: 0).remainingPerDay, 1200000);
    });

    test('kalimat Rupi tetap sama dan tidak pernah memuat angka', () {
      expect(_advise(2020000, 28000).line, _advise(2020000, 28000).line);
      for (final verdict in PurchaseVerdict.values) {
        for (final line in verdict.lines) {
          expect(RegExp(r'\d|%|Rp').hasMatch(line), isFalse, reason: line);
        }
      }
    });
  });

  group('PriceScreenshotParser', () {
    test('mengambil harga promo dan nama dari halaman produk', () {
      final result = PriceScreenshotParser.parse([
        _line('Rp749.000', 900, 58),
        _line('Rp1.299.000', 965, 28),
        _line('42% OFF', 965, 28),
        _line('Cicilan 0% Rp62.417/bln', 1010, 26),
        _line('Sepatu Lari Pria Ringan Anti Slip Original', 1060, 36),
        _line('4.9 | 2,1rb terjual', 1120, 26),
        _line('Voucher Rp50.000', 1180, 26),
        _line('Beli Sekarang', 1900, 34),
      ]);
      expect(result?.price, 749000);
      expect(result?.title, 'Sepatu Lari Pria Ringan Anti');
      expect(result?.isCartTotal, isFalse);
    });

    test('mengambil total walau label dan angkanya terpisah', () {
      final result = PriceScreenshotParser.parse([
        _line('Keranjang Saya (3)', 80, 40),
        _line('Rp129.000', 400, 34),
        _line('Rp89.500', 700, 34),
        _line('Subtotal Pengiriman Rp18.000', 1200, 28),
        _line('Total Pembayaran', 1800, 30),
        _line('Rp236.500', 1803, 36),
        _line('Buat Pesanan', 1870, 34),
      ]);
      expect(result?.price, 236500);
      expect(result?.isCartTotal, isTrue);
    });

    test('membaca singkatan, sen, harga coret, dan rentang varian', () {
      double? price(String text) =>
          PriceScreenshotParser.parse([_line(text, 10)])?.price;
      expect(price('Rp129rb'), 129000);
      expect(price('Rp 1,2jt'), 1200000);
      expect(price('IDR 150.000,00'), 150000);
      expect(price('Rp 1,299,000'), 1299000);
      expect(price('Rp129.000 Rp250.000'), 129000);
      expect(price('Rp50.000 - Rp120.000'), 120000);
    });

    test('mengaku tidak menemukan harga', () {
      expect(PriceScreenshotParser.parse(const []), isNull);
      expect(
        PriceScreenshotParser.parse([
          _line('Halo, apa kabar?', 10),
          _line('Gratis ongkir Rp20.000', 60),
          _line('Cashback Rp15.000', 100),
        ]),
        isNull,
      );
    });
  });

  group('Coba Dulu', () {
    Future<FinanceProvider> open(
      WidgetTester tester, {
      double? wallet,
      ScreenshotPriceReader? readScreenshot,
    }) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final finance = FinanceProvider();
      await tester.pumpWidget(
        ChangeNotifierProvider<FinanceProvider>.value(
          value: finance,
          child: MaterialApp(
            theme: SakuTheme.buildTheme(),
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => TryFirstSimulatorSheet(
                      onContinueToScan: () {},
                      readScreenshot: readScreenshot,
                    ),
                  ),
                  child: const Text('Buka'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (wallet != null) {
        await finance.addWallet(
          name: 'BCA',
          type: WalletType.bank,
          accountSuffix: '1234',
          initialBalance: wallet,
          theme: WalletCardTheme.blue,
        );
      }
      await tester.tap(find.text('Buka'));
      await tester.pumpAndSettle();
      return finance;
    }

    testWidgets('bisa dijawab tanpa dompet, dan sisa uangnya tidak disimpan', (
      tester,
    ) async {
      final finance = await open(tester);
      expect(find.text('Sisa Uangmu Sekarang'), findsOneWidget);

      await tester.enterText(find.byType(TextField).at(0), '750000');
      await tester.pumpAndSettle();
      expect(find.byType(PurchaseVerdictCard), findsNothing);
      expect(find.textContaining('nanti Rupi yang jawab'), findsOneWidget);

      await tester.enterText(find.byType(TextField).at(2), '1000000');
      await tester.pumpAndSettle();
      expect(find.text('Boleh, tapi pikir lagi'), findsOneWidget);
      expect(find.text('Sisa Rp 250.000'), findsOneWidget);
      expect(finance.wallets, isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('mengisi harga dan nama dari screenshot', (tester) async {
      await open(
        tester,
        wallet: 2020000,
        readScreenshot: () async =>
            (found: const ScreenshotPrice(price: 749000, title: 'Sepatu Lari')),
      );
      expect(find.text('Sisa Uangmu Sekarang'), findsNothing);

      await tester.tap(find.byTooltip('Baca harga dari screenshot'));
      await tester.pumpAndSettle();
      expect(find.text('749.000'), findsOneWidget);
      expect(find.text('Sepatu Lari'), findsOneWidget);
      expect(find.text('Boleh!'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('batal memilih screenshot tidak mengubah apa pun', (
      tester,
    ) async {
      await open(tester, wallet: 2020000, readScreenshot: () async => null);
      await tester.tap(find.byTooltip('Baca harga dari screenshot'));
      await tester.pumpAndSettle();
      expect(find.byType(PurchaseVerdictCard), findsNothing);
      expect(find.text('Harganya belum terbaca'), findsNothing);
    });

    testWidgets('gambar yang dibagikan 1080x1350 dan tanpa saldo', (
      tester,
    ) async {
      await open(tester, wallet: 2020000);
      await tester.enterText(find.byType(TextField).at(0), '1250000');
      await tester.enterText(find.byType(TextField).at(1), 'Sepatu lari');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Bagikan kata Rupi'));
      await tester.tap(find.text('Bagikan kata Rupi'));
      await tester.pumpAndSettle();
      expect(find.byType(ShareVerdictSheet), findsOneWidget);
      expect(tester.takeException(), isNull);

      final poster = find.byType(PurchaseVerdictPoster);
      String posterText() => tester
          .widgetList<RichText>(
            find.descendant(of: poster, matching: find.byType(RichText)),
          )
          .map((w) => w.text.toPlainText())
          .join(' ')
          .replaceAll('\u00A0', ' ');

      expect(posterText(), contains('Sepatu lari'));
      expect(posterText(), contains('Rp 1.250.000'));
      expect(posterText(), isNot(contains('2.020.000')));
      expect(posterText(), isNot(contains('770.000')));
      expect(posterText(), isNot(contains('%')));

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(posterText(), isNot(contains('Rp')));

      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.ancestor(of: poster, matching: find.byType(RepaintBoundary)).first,
      );
      await tester.runAsync(() async {
        final png = await VerdictShareService.renderPng(boundary);
        int at(int i) =>
            png[i] << 24 | png[i + 1] << 16 | png[i + 2] << 8 | png[i + 3];
        expect(at(16), 1080);
        expect(at(20), 1350);
      });
    });
  });
}
