import 'package:flutter_test/flutter_test.dart';
import 'package:sakuflow/src/data/transaction_model.dart';
import 'package:sakuflow/src/data/wallet_model.dart';
import 'package:sakuflow/src/lib/receipt_parser.dart';
import 'package:sakuflow/src/lib/receipt_total_finder.dart';

void main() {
  group('ReceiptParser', () {
    test('parses Indomaret receipt accurately and ignores change/cash lines', () {
      final result = ReceiptParser.parse(
        ReceiptParser.sampleReceipts[0].rawText,
        isSimulated: true,
      );

      expect(result.merchant.toLowerCase(), contains('indomaret'));
      expect(result.totalAmount, 143500);
      expect(result.discountAmount, 5000);
      expect(result.categoryId, 'groceries');
      expect(result.items.length, 5);
      expect(result.detectedDate.year, 2026);
      expect(result.detectedDate.month, 12);
      expect(result.detectedDate.day, 12);
    });

    test('parses Kopi Kenangan receipt with Rp prefix and categorizes as food', () {
      final result = ReceiptParser.parse(
        ReceiptParser.sampleReceipts[1].rawText,
        isSimulated: true,
      );

      expect(result.merchant.toLowerCase(), contains('kopi kenangan'));
      expect(result.totalAmount, 93500);
      expect(result.categoryId, 'food');
      expect(result.items.length, 3);
    });

    test('parses pharmacy receipt and prioritizes TOTAL HARGA over TUNAI', () {
      final result = ReceiptParser.parse(
        ReceiptParser.sampleReceipts[2].rawText,
        isSimulated: true,
      );

      expect(result.merchant.toLowerCase(), contains('kimia farma'));
      expect(result.totalAmount, 97500);
      expect(result.categoryId, 'health');
    });

    test(
      'parses ShopeeFood voucher screenshot accurately (Rp10.500 final total, ignores Rp33.000 strikethroughs & status bar clock)',
      () {
        const shopeeFoodOcr = '''
11:56 4 0  82
Rincian Pesananmu
VOUCHER DISKON S.D. 50RB  PAKET HEMAT DISKON S.D. 54%  45RB  35RB  Iklan
Rincian Pesanan  Ubah
1 x PAKET BAPUT 1  Rp0
Voucher Deals Digunakan  Rp33.000
Sambal Matah, Nasi putih
1 x PAKET BAPUT 1  Rp0
Voucher Deals Digunakan  Rp33.000
Sambal Matah, Nasi putih
Subtotal Pesanan (2 menu)  Rp0
Biaya Pengiriman  Rp5.500
Biaya Layanan  Rp5.000
Paid  Rp10.500
Sudah termasuk pajak
Informasi Pesanan
Catatan Tambahan  Tidak ada
No. Pesanan  3389181672019968591  SALIN
Waktu Pemesanan  14 Des 2026 11:53
Waktu Pembayaran  14 Des 2026 11:53
Pembayaran  ShopeePay
Batalkan Pesanan
''';

        final result = ReceiptParser.parse(shopeeFoodOcr);

        expect(result.totalAmount, 10500);
        expect(result.discountAmount, 66000);
        expect(result.merchant, isNot(contains('11:56')));
        expect(result.merchant.toLowerCase(), contains('shopeefood'));
        expect(result.detectedDate.year, 2026);
        expect(result.detectedDate.month, 12);
        expect(result.detectedDate.day, 14);
        expect(
          result.items.any((i) => i.name.toLowerCase().contains('voucher')),
          isFalse,
        );
        expect(
          result.items.any((i) => i.name.toLowerCase().contains('paid')),
          isFalse,
        );
        expect(result.items.length, 4); // 2x Paket Baput 1 (Rp0) + Pengiriman + Layanan
      },
    );

    test(
      'detects final total above "Sudah termasuk pajak" even if Paid stamp is unreadable',
      () {
        const ocrWithoutPaidWord = '''
12:00
Rincian Pesananmu
1 x PAKET BAPUT 1  Rp0
Voucher Deals Digunakan  Rp33.000
Subtotal Pesanan (1 menu)  Rp0
Biaya Pengiriman  Rp5.500
Biaya Layanan  Rp5.000
Rp10.500
Sudah termasuk pajak
Pembayaran  ShopeePay
''';
        final result = ReceiptParser.parse(ocrWithoutPaidWord);
        expect(result.totalAmount, 10500);
        expect(result.discountAmount, 33000);
        expect(result.categoryId, 'food');
      },
    );

    test(
      'parses ShopeePay KFC payment proof accurately (Rp2.012 paid, Rp38.988 saved, merchant KFC Mega Mall A.Yani)',
      () {
        const shopeePayOcr = '''
15:15 3.17 KB/s 98
Rincian Pembayaran
-Rp2.012
Berhasil
Total Penghematan Rp38.988
Lihat Bukti Transaksi yang Asli
Rincian Pesanan
Bayar Ke  KFC MEGA MALL
A.YANI
Waktu Selesai  12 Des 2026 12:09
Kamu Membayar  Rp2.012
Total Pembelian  Rp41.000
KFC Super Besar 1 Rp12 12...  -Rp38.988
Transaksi SN  ATHjndfkqkb5j
Order SN  141506156940696379
Metode Pembayaran  Saldo ShopeePay
Nama Pengakuisisi  Bank Mandiri
Split Bill
''';

        final result = ReceiptParser.parse(shopeePayOcr);
        expect(result.totalAmount, 2012);
        expect(result.discountAmount, 38988);
        expect(result.originalAmount, 41000);
        expect(result.merchant.toLowerCase(), contains('kfc mega mall'));
        expect(result.categoryId, 'food');
        expect(result.detectedDate.year, 2026);
        expect(result.detectedDate.month, 12);
        expect(result.detectedDate.day, 12);
      },
    );

    test(
      'parses myBCA / BCA Mobile QRIS proof accurately (Rp72.000,00, Najla 104, Sembako — ignores Terminal ID, Merchant PAN, RRN, postal code, and BCA watermarks)',
      () {
        const bcaQrisOcr = '''
BCA
Pembayaran QRIS Berhasil
BCA
Rp72.000,00  BCA
14/12/2026 - 21:17:59 WIB
Pembayaran ke  BCA  najla 104, Sembako
Pengakuisisi  DANA
Lokasi Merchant  Bandung, 40257, ID
Merchant PAN  9360091530361494771  BCA
Terminal ID  036149477
Dari  6075****92
Customer PAN  9360001410294018964
RRN  187449526
Ref  95031202612142117569743C0
C9B44875D5
''';

        final result = ReceiptParser.parse(bcaQrisOcr);
        expect(result.totalAmount, 72000);
        expect(result.merchant, 'Najla 104, Sembako');
        expect(result.categoryId, 'groceries');
        expect(result.detectedDate.year, 2026);
        expect(result.detectedDate.month, 12);
        expect(result.detectedDate.day, 14);
        expect(result.detectedDate.hour, 21);
        expect(result.detectedDate.minute, 17);
        expect(result.items, isEmpty);
      },
    );

    test(
      'parses column-split BCA Mobile QRIS OCR layout accurately',
      () {
        const columnSplitBcaOcr = '''
BCA
Pembayaran QRIS Berhasil
Rp72.000,00
14/12/2026 - 21:17:59 WIB
Pembayaran ke
Pengakuisisi
Lokasi Merchant
Merchant PAN
Terminal ID
Dari
Customer PAN
RRN
Ref
najla 104, Sembako
DANA
Bandung, 40257, ID
9360091530361494771
036149477
6075****92
9360001410294018964
187449526
95031202612142117569743C0
''';

        final result = ReceiptParser.parse(columnSplitBcaOcr);
        expect(result.totalAmount, 72000);
        expect(result.merchant, 'Najla 104, Sembako');
        expect(result.categoryId, 'groceries');
      },
    );

    test(
      'parses classic BCA Mobile m-Transfer BERHASIL proof accurately',
      () {
        const bcaMTransferOcr = '''
m-Transfer
BERHASIL
14/12 21:17:59
0123456789
BUDI SANTOSO
Rp. 150.000,00
Berita : Bayar kos bulanan
No. Ref : 202612140012345678
''';

        final result = ReceiptParser.parse(bcaMTransferOcr);
        expect(result.totalAmount, 150000);
        expect(result.merchant, 'Budi Santoso');
        expect(result.detectedDate.month, 12);
        expect(result.detectedDate.day, 14);
        expect(result.detectedDate.hour, 21);
        expect(result.detectedDate.minute, 17);
      },
    );

    test(
      'parses BCA BI-FAST transfer proof with Nominal + Biaya Admin + Total accurately',
      () {
        const bcaBiFastOcr = '''
Transfer Berhasil
15 Des 2026 09:30 WIB
Penerima  SITI AMINAH
Bank Tujuan  Bank Mandiri
No. Rekening  1320098765432
Nominal  Rp 250.000,00
Biaya Admin  Rp 2.500,00
Total  Rp 252.500,00
No. Referensi  2026121509300012345
''';

        final result = ReceiptParser.parse(bcaBiFastOcr);
        expect(result.totalAmount, 252500);
        expect(result.merchant, 'Siti Aminah');
        expect(result.detectedDate.year, 2026);
        expect(result.detectedDate.month, 12);
        expect(result.detectedDate.day, 15);
      },
    );

    test(
      'parses MR.D.I.Y. thermal receipt accurately (Total Incl. PPN Rp 125.000, 6 multi-line SKU items, ignores PPN included in total Rp 12.387)',
      () {
        const mrDiyReceiptOcr = '''
MR.D.I.Y.
PT. DAYA INDAH YASA
(NPWP:081.976.338.4-063.000)
Gedung AIA Central, Lantai 30
Jalan Jenderal Sudirman Kav.48A
Jakarta Selatan - 12930
(FS Ruko Benua Melayu Darat Pontianak Se
-INVOICE-
KIKY KERTAS KADO IP JUMBO GULUNG 3IN1
3109843           1 X    7.500     7.500
0.5MM GEL PEN BLK 4PCS_CS-169#
AE083AE084 - 12/432
8952240           1 X   12.000    12.000
A6 NOTEBOOK_PPXQ029-2 A6#
AC236 - 10/60/240
8954140           1 X   18.000    18.000
NOTEBOOK 20.7*14CM_WXS-015#
DB015 - 12/144
8953272           1 X   17.500    17.500
KEY CHAIN D8#-1S/12S
AB231 - 20/1200
9071987           1 X    8.000     8.000
MEN SANDALS 81-5#
9039076           1 X   62.000    62.000
Item(s) : 6                  Qty(s) : 6
Total Incl. PPN              Rp 125.000
GO-MOBILE (E-WALLET)         Rp 125.000
PPN included in total        Rp  12.387
16-12-26 20:55 SH02 KW1020 T3 R000025455
OPERATOR ID-XPTK-YAYANG FITRIA
''';

        final result = ReceiptParser.parse(mrDiyReceiptOcr);
        expect(result.totalAmount, 125000);
        expect(result.merchant, 'MR.D.I.Y.');
        expect(result.categoryId, 'shopping');
        expect(result.discountAmount, 0);
        expect(result.detectedDate.year, 2026);
        expect(result.detectedDate.month, 12);
        expect(result.detectedDate.day, 16);
        expect(result.detectedDate.hour, 20);
        expect(result.detectedDate.minute, 55);
        expect(result.items.length, 6);
        expect(
          result.items.fold<double>(0, (sum, i) => sum + i.price),
          125000,
        );
        expect(result.items[0].name.toLowerCase(), contains('kertas kado'));
        expect(result.items[1].name.toLowerCase(), contains('gel pen'));
        expect(result.items[2].name.toLowerCase(), contains('notebook'));
        expect(result.items[5].name.toLowerCase(), contains('men sandals'));
        expect(
          result.items.any((i) => i.name.contains('18.000')),
          isFalse,
        );
        expect(
          result.items.any((i) => i.name.toLowerCase().contains('go-mobile')),
          isFalse,
        );
        expect(
          result.items.any((i) => i.name.toLowerCase().contains('ppn')),
          isFalse,
        );
      },
    );

    test(
      'parses skewed / column-split MR.D.I.Y. OCR with detached barcode and slashed-zero typos',
      () {
        const skewedMrDiyOcr = '''
MR.D.I.Y.
PT. DAYA INDAH YASA
-INVOICE-
KIKY KERTAS KADO IP JUMBO GULUNG 3IN1
3109843  1 X  7.5OO  7.500
0.5MM GEL PEN BLK 4PCS_CS-169#
AE083AE084 - 12/432
8952240  1 X  12.000  12.000
A6 NOTEBOOK_PPXQ029-2 A6#
AC236 - 10/60/240
8954140
1 X  18.000  18.000
NOTEBOOK 20.7*14CM_WXS-015#
DBo15 12/144
8953272  1 X  17.500  17.500
KEY CHAIN D8#-1S/12S
AB231 20/120e
9071987  1 X  8.000  8.000
MEN SANDALS 81-5#
9039076  1 X  62.000  62.000
Item(s) : 6
Qty(s) : 6
Total Incl. PPN
GO-MOBILE (E-WALLET)
Rp 125.O00
Rp 125.000
PPN included in total
Rp 12.387
16-12-26 20:55 SH02 KW1020 T3 R000025455
''';

        final result = ReceiptParser.parse(skewedMrDiyOcr);
        expect(result.totalAmount, 125000);
        expect(result.merchant, 'MR.D.I.Y.');
        expect(result.items.length, 6);
        expect(result.items[2].name.toLowerCase(), contains('notebook'));
        expect(result.items[2].price, 18000);
        expect(
          result.items.any((i) => i.name.contains('18.000')),
          isFalse,
        );
      },
    );

    test(
      'falls back cleanly to summing all 6 multi-line items if Total Incl. PPN label is unreadable',
      () {
        const unreadableTotalMrDiyOcr = '''
MR.D.I.Y.
-INVOICE-
KIKY KERTAS KADO IP JUMBO GULUNG 3IN1
3109843  1 X  7.500  7.500
0.5MM GEL PEN BLK 4PCS_CS-169#
AE083AE084 - 12/432
8952240  1 X  12.000  12.000
A6 NOTEBOOK_PPXQ029-2 A6#
AC236 - 10/60/240
8954140
1 X  18.000  18.000
NOTEBOOK 20.7*14CM_WXS-015#
DBo15 12/144
8953272  1 X  17.500  17.500
KEY CHAIN D8#-1S/12S
AB231 20/120e
9071987  1 X  8.000  8.000
MEN SANDALS 81-5#
9039076  1 X  62.000  62.000
PPN included in total  Rp 12.387
16-12-26 20:55
''';

        final result = ReceiptParser.parse(unreadableTotalMrDiyOcr);
        expect(result.totalAmount, 125000);
        expect(result.items.length, 6);
      },
    );

    test(
      'detects Alfamart TOPUP DANA (BI SNAP) paid with TUNAI as Top Up transfer from Cash to E-Wallet',
      () {
        const alfamartTopUpDanaOcr = '''
ALFAMART SUWIGNYO / 081294675527
SUWIGNYO [SWGY]
ALFA TOWER LT.12, ALAM SUTERA, TANGERANG
NPWP 01.336.238.9-054.000
JL. SUWIGNYO RT 005 RW 10 PONTIANAK
-----------------------------------------
.: TOPUP DANA (BI SNAP) :.
TGL TRANS     : 18-12-2026 12:37:08
ID TRANSAKSI  : D745872051
NO HANDPHONE  : 089691349429
NAMA KONSUMEN : DNID ABYXX PERXXXX PU TXX
NO REFERENSI  : 2026121810121481030100166652535366644

NOMINAL       : Rp.100.000,-
BIAYA ADMIN   : Rp.0,-
TOTAL PEMBAYARAN : Rp.100.000,-

DETAIL BAYAR
TOTAL TAGIHAN : Rp.100.000,-
TOTAL DISKON  : Rp.0,-
SETELAH DISKON: Rp.100.000,-

TUNAI         : Rp.100.000,-
NON TUNAI/KARTU : Rp.0,-
VOUCHER       : Rp.0,-
''';

        final result = ReceiptParser.parse(alfamartTopUpDanaOcr);
        expect(result.detectedType, TransactionType.transfer);
        expect(result.isTopUp, isTrue);
        expect(result.totalAmount, 100000);
        expect(result.adminFee, 0);
        expect(result.discountAmount, 0);
        expect(result.merchant, 'Top Up DANA - Alfamart');
        expect(result.suggestedSourceWalletType, WalletType.cash);
        expect(result.suggestedDestinationWalletType, WalletType.ewallet);
        expect(result.suggestedDestinationHint, 'DANA');
        expect(result.detectedDate.year, 2026);
        expect(result.detectedDate.month, 12);
        expect(result.detectedDate.day, 18);
        expect(result.items, isEmpty);
      },
    );

    test(
      'separates Top-Up principal NOMINAL and BIAYA ADMIN accurately when admin fee > 0',
      () {
        const indomaretTopUpWithFee = '''
INDOMARET SUDIRMAN
TOP UP GOPAY
TGL TRANS : 18-12-2026 14:10:00
NOMINAL : Rp.50.000,-
BIAYA ADMIN : Rp.2.000,-
TOTAL PEMBAYARAN : Rp.52.000,-
TUNAI : Rp.52.000,-
''';

        final result = ReceiptParser.parse(indomaretTopUpWithFee);
        expect(result.detectedType, TransactionType.transfer);
        expect(result.totalAmount, 50000);
        expect(result.adminFee, 2000);
        expect(result.merchant, 'Top Up GoPay - Indomaret');
        expect(result.suggestedSourceWalletType, WalletType.cash);
        expect(result.suggestedDestinationWalletType, WalletType.ewallet);
        expect(result.suggestedDestinationHint, 'GoPay');
      },
    );

    test(
      'reads CB MART receipt: "Ttl Belanja" is the total, not CASH plus CHANGE',
      () {
        const cbMart = '''
CB MART
DESA DURIAN
KUBU RAYA
Kasir : AINUN .  Tgl : 25-12-2026
0038457 - OISHI PILLOW DURIAN 100GR
1.000 x  10.900 =  10.900
0031446 - MAKARONI BON CABE KEJU LV2 150
1.000 x  9.500 =  9.500
0030726 - MAYORA KALPA COKLAT KELAPA 24G
1.000 x  2.000 =  2.000
Ttl Belanja (3 Item)  22.400
CASH..................... =  100.000
CHANGE  77.600
BARANG YANG SUDAH DIBELI
TIDAK DAPAT DIKEMBALIKAN
TERIMA KASIH
''';
        final result = ReceiptParser.parse(cbMart, now: DateTime(2026, 12, 26));
        expect(result.totalAmount, 22400);
        expect(result.totalCheck, ReceiptTotalCheck.matchesChange);
        expect(result.merchant, 'CB Mart');
        expect(result.categoryId, 'groceries');
        expect(result.suggestedSourceWalletType, WalletType.cash);
        expect(result.detectedDate.day, 25);
        expect(result.items.map((i) => i.price), [10900, 9500, 2000]);
        expect(result.items.every((i) => i.quantity == 1), isTrue);
        expect(result.items.first.name, 'Oishi Pillow Durian 100gr');
      },
    );
  });
}
