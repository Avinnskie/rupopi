import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuflow/src/components/organisms/receipt_review_view.dart';
import 'package:sakuflow/src/components/providers/finance_provider.dart';
import 'package:sakuflow/src/data/transaction_model.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/receipt_bitmap.dart';
import 'package:sakuflow/src/lib/receipt_header_reader.dart';
import 'package:sakuflow/src/lib/receipt_item_reader.dart';
import 'package:sakuflow/src/lib/receipt_layout.dart';
import 'package:sakuflow/src/lib/receipt_parser.dart';
import 'package:sakuflow/src/lib/receipt_text_repair.dart';
import 'package:sakuflow/src/lib/receipt_total_finder.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final now = DateTime(2026, 12, 25, 21);

  List<ReceiptRow> rows(String text) => [
    for (final line in text.trim().split('\n'))
      ReceiptRow(text: line, height: 20),
  ];

  group('ReceiptTextRepair', () {
    test('angka yang terbaca huruf dan titik yang berubah dibetulkan', () {
      expect(ReceiptTextRepair.line('TOTAL  l0.9OO'), 'TOTAL  10.900');
      expect(ReceiptTextRepair.line('CASH  100:000'), 'CASH  100.000');
      expect(ReceiptTextRepair.line('Total  22 . 400'), 'Total  22.400');
      expect(ReceiptTextRepair.line('Jam 19:43:20'), 'Jam 19:43:20');
      expect(ReceiptTextRepair.line('T O T A L  5.000'), 'TOTAL  5.000');
    });

    test('label rusak dikenali tanpa mengubah nama barang', () {
      expect(ReceiptTextRepair.label('T0TAL'), 'TOTAL');
      expect(ReceiptTextRepair.label('Ttl Belanja'), 'TOTAL BELANJA');
      expect(ReceiptTextRepair.label('KEMBALl'), 'KEMBALI');
      expect(ReceiptTextRepair.label('TUNA KALENG'), 'TUNA KALENG');
      expect(ReceiptTextRepair.label('SERVICE CHARGE'), 'SERVICE CHARGE');
    });

    test('kata usaha di nama toko dibetulkan', () {
      expect(ReceiptTextRepair.shopName('CB Makt'), 'CB MART');
      expect(ReceiptTextRepair.shopName('AP0TEK SEHAT'), 'APOTEK SEHAT');
      expect(ReceiptTextRepair.shopName('Kedai Senja'), 'Kedai Senja');
    });
  });

  group('ReceiptTotalFinder', () {
    ReceiptTotal find(String text) => ReceiptTotalFinder.find([
      ReceiptTotalFinder.figuresIn(text.trim().split('\n')),
    ])!;

    test(
      'total terbukti dari uang dan kembalian walau labelnya tak dikenal',
      () {
        final total = find('''
Nasi Goreng  25.000
Jus Alpukat  10.000
35.000
Tunai  50.000
Kembali  15.000''');
        expect(total.amount, 35000);
        expect(total.check, ReceiptTotalCheck.matchesChange);
      },
    );

    test('pembulatan, pajak, dan urutan yang terbalik', () {
      expect(
        find('''
TOTAL  45.450
PEMBULATAN  50
TOTAL BAYAR  45.500
QRIS  45.500''').amount,
        45500,
      );
      expect(
        find('''
SUB TOTAL  200,000
SERVICE 5%  10,000
TAX 10%  21,000
TOTAL  231,000''').check,
        ReceiptTotalCheck.matchesBreakdown,
      );
      expect(
        find('''
Tunai  20.000
Kembalian  2.000
Total  18.000''').amount,
        18000,
      );
    });

    test('"PPN included in total" bukan totalnya', () {
      expect(
        find('''
Total Incl. PPN  Rp 125.000
GO-MOBILE (E-WALLET)  Rp 125.000
PPN included in total  Rp 12.387''').amount,
        125000,
      );
    });

    test('dua hasil baca saling melengkapi', () {
      final total = ReceiptTotalFinder.find([
        ReceiptTotalFinder.figuresIn(['Ttl Belanja  22.400', 'CASH', 'CHANGE']),
        ReceiptTotalFinder.figuresIn(['CASH  100.000', 'CHANGE  77.600']),
      ])!;
      expect(total.amount, 22400);
      expect(total.check, ReceiptTotalCheck.matchesChange);
    });

    test('nominal yang meragukan tetap menawarkan pilihan lain', () {
      final total = find('''
Barang A  12.000
Barang B  30.000
Total  43.000''');
      expect(total.check.isProven, isFalse);
      expect(total.alternatives, containsAll([12000, 30000]));
    });
  });

  test('daftar barang dari beberapa bentuk struk', () {
    final columns = ReceiptItemReader.read([
      'INDOMARET',
      '20.12.26-19:43 2.1.25 T4K2 118',
      'AQUA AIR MNRL 600  2  3500  7,000',
      'SARI ROTI TWR KPS  1 16300 16,300',
      'HARGA JUAL :  23,300',
      'TUNAI :  50,000',
    ]);
    expect(columns.map((i) => (i.quantity, i.price)), [(2, 7000), (1, 16300)]);

    final below = ReceiptItemReader.read([
      'PARACETAMOL 500 TAB  2 STRIP',
      '4.500  9.000',
      'Total Rp.  9.000',
    ]);
    expect(below.single.name, 'Paracetamol 500 Tab');
    expect(below.single.quantity, 2);

    final weighed = ReceiptItemReader.read([
      'APEL FUJI',
      '0.852 @ 45,000  38,340',
      'TOTAL  38,340',
    ]);
    expect(weighed.single.price, 38340);
    expect(weighed.single.quantity, 1);
  });

  group('ReceiptHeaderReader', () {
    test('toko yang pernah dicatat membetulkan nama yang salah terbaca', () {
      final merchant = ReceiptHeaderReader.merchant(
        rows('CE Makt\nDESA DURIAN\nKUBU RAYA'),
        known: const [(name: 'CB Mart', categoryId: 'groceries')],
      )!;
      expect(merchant.name, 'CB Mart');
      expect(merchant.categoryId, 'groceries');
    });

    test('toko yang berbeda tidak ikut tertukar', () {
      final merchant = ReceiptHeaderReader.merchant(
        rows('TOKO MAJU JAYA\nPasar Flamboyan'),
        known: const [(name: 'CB Mart', categoryId: 'groceries')],
      )!;
      expect(merchant.name, 'Toko Maju Jaya');
    });

    test('merek dikenali dari salah baca dan nama perusahaannya', () {
      expect(
        ReceiptHeaderReader.merchant(rows('IND0MARET FRESH'))!.name,
        'Indomaret Fresh',
      );
      expect(
        ReceiptHeaderReader.merchant(
          rows('=====\nPT INDOMARCO PRISMATAMA'),
        )!.name,
        'Indomaret',
      );
    });

    test('berbagai penulisan tanggal', () {
      DateTime? read(String line) => ReceiptHeaderReader.date([line], now);
      expect(read('Tgl : 25-12-2026')!.day, 25);
      expect(
        read('20.12.26-19:43 2.1.25 T4K2'),
        DateTime(2026, 12, 20, 19, 43),
      );
      expect(read("Chk 7781 Dec07'26 04:31PM"), DateTime(2026, 12, 7, 16, 31));
      expect(read('17/12/202610:02'), DateTime(2026, 12, 17, 10, 2));
      expect(read('NPWP 01.337.994.6-092.000'), isNull);
    });
  });

  test('label dan harga tetap sebaris di foto yang miring', () {
    const tilt = 3 * math.pi / 180;
    OcrPiece piece(String text, double x, double y, double width) {
      math.Point<double> at(double px, double py) => math.Point(
        px * math.cos(tilt) - py * math.sin(tilt),
        px * math.sin(tilt) + py * math.cos(tilt),
      );
      return OcrPiece(text, [
        at(x, y),
        at(x + width, y),
        at(x + width, y + 20),
        at(x, y + 20),
      ]);
    }

    final result = ReceiptLayout.rows([
      for (var i = 0; i < 4; i++) ...[
        piece('BARANG $i', 0, i * 28, 160),
        piece('$i.000', 620, i * 28, 70),
      ],
    ]);
    expect(result.map((r) => r.text), [
      for (var i = 0; i < 4; i++) 'BARANG $i  $i.000',
    ]);
  });

  test('foto pudar di atas meja gelap dipotong dan tintanya digelapkan', () {
    const width = 600;
    const height = 800;
    final pixels = Uint8List(width * height)..fillRange(0, width * height, 40);
    for (var y = 120; y < 700; y++) {
      for (var x = 100; x < 480; x++) {
        // Tinta pudar: hanya sedikit lebih gelap dari kertasnya.
        final isInk = y % 24 < 5 && x > 140 && x < 440 && x % 12 < 6;
        pixels[y * width + x] = isInk ? 168 : 200;
      }
    }
    final photo = ReceiptBitmap(pixels, width, height);
    final paper = photo.paperBounds()!;
    expect(paper.left, inInclusiveRange(80, 105));
    expect(paper.right, inInclusiveRange(475, 500));
    expect(paper.top, inInclusiveRange(100, 125));

    final clear = photo.croppedToPaper().readable(paper.width);
    int at(int x, int y) =>
        clear.pixels[(y - paper.top) * clear.width + x - paper.left];
    final ink = at(291, 362);
    final blank = at(291, 374);
    expect(blank - ink, greaterThan(120));
  });

  test('beberapa hasil baca digabung menjadi satu struk', () {
    final result = ReceiptParser.parseReadings([
      rows('''
CE NORT
DEGA TURTAN
DO3845-DISHI PILLOW DURIAN 1DUR
1.000N  10.900  10:90
OD31466 - MAKARONI BON CABE KEJU LV2
1.000x  500  9.500
Tl Belanja  22,400
CASH...  00000
CHANGE  7.600'''),
      rows('''
CB MART
DESA DURIAN
Ttl Belanja  22.400
CASH..  100.000
CHANGE  77.600'''),
    ], now: now);
    expect(result.totalAmount, 22400);
    expect(result.totalCheck, ReceiptTotalCheck.matchesChange);
    expect(result.merchant, 'CB Mart');
    expect(result.items.length, 2);
  });

  testWidgets('tinjauan struk menunjukkan bukti atau menawarkan total lain', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    Future<TextEditingController> show(String text) async {
      final result = ReceiptParser.parse(text, now: now);
      final amount = TextEditingController(
        text: result.totalAmount.toStringAsFixed(0),
      );
      final empty = TextEditingController();
      addTearDown(amount.dispose);
      addTearDown(empty.dispose);
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: SakuTheme.buildTheme(),
          home: Scaffold(
            body: ReceiptReviewView(
              result: result,
              merchantController: empty,
              amountController: amount,
              discountController: empty,
              noteController: empty,
              selectedDate: now,
              selectedCategoryId: result.categoryId,
              wallets: const [],
              activeWalletId: null,
              isScanning: false,
              isSaving: false,
              onRetake: () {},
              onPickGallery: () {},
              onPickDate: () {},
              onSelectCategory: (_) {},
              onSelectWallet: (_) {},
              onDiscountChanged: () {},
              onSave: () {},
            ),
          ),
        ),
      );
      await tester.pump();
      return amount;
    }

    await show('Total  18.000\nTunai  20.000\nKembali  2.000');
    expect(find.text('Cocok dengan uang dan kembaliannya'), findsOneWidget);

    final amount = await show('Beras  65.000\nTotal  62.400\n74.500');
    expect(find.textContaining('Bukan ini totalnya?'), findsOneWidget);
    await tester.tap(find.text('Rp 74.500'));
    await tester.pump();
    expect(amount.text, '74.500');
    expect(find.text('Rp 62.400'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('nama toko yang dibetulkan dipakai di scan berikutnya', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final finance = FinanceProvider();
    await finance.initialize();
    Future<void> save(String merchant, String category) =>
        finance.addTransaction(
          walletId: finance.wallets.first.id,
          title: merchant,
          merchant: merchant,
          categoryId: category,
          type: TransactionType.expense,
          amount: 22400,
        );
    // Sekali tersimpan salah, lalu dibetulkan di belanja berikutnya.
    await save('CE Makt', 'groceries');
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await save('CB Mart', 'groceries');

    final result = ReceiptParser.parse(
      'CE Makt\nDESA DURIAN\nTtl Belanja  22.400',
      known: finance.knownMerchants,
      now: now,
    );
    expect(result.merchant, 'CB Mart');
    expect(result.isMerchantRecognized, isTrue);
  });
}
