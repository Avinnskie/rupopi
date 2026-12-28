import '../data/category_catalog.dart';
import '../data/receipt_scan_result.dart';
import '../data/transaction_model.dart';
import '../data/wallet_model.dart';
import 'receipt_header_reader.dart';
import 'receipt_item_reader.dart';
import 'receipt_layout.dart';
import 'receipt_text_repair.dart';
import 'receipt_total_finder.dart';

class DemoReceiptTemplate {
  const DemoReceiptTemplate({
    required this.label,
    required this.subtitle,
    required this.rawText,
  });

  final String label;
  final String subtitle;
  final String rawText;
}

class ReceiptParser {
  ReceiptParser._();

  static const List<DemoReceiptTemplate> sampleReceipts = [
    DemoReceiptTemplate(
      label: 'Struk Indomaret',
      subtitle: 'Belanja harian - 5 item',
      rawText: '''
INDOMARET POINT SUDIRMAN
JL. JEND. SUDIRMAN NO. 45 JAKARTA
12/12/2026 14:22:18
--------------------------------
SUSU ULTRA FULL CREAM 1L  2x  38.000
INDOMIE GORENG 5PCS       1x  16.500
MINYAK GORENG BIMOLI 2L   1x  39.000
TELUR AYAM OMEGA 10       1x  32.000
ROTI TAWAR SARI ROTI      1x  23.000
--------------------------------
SUBTOTAL                     148.500
DISKON MEMBER                 -5.000
GRAND TOTAL                  143.500
QRIS BCA                     143.500
KEMBALI                            0
TERIMA KASIH SELAMAT BELANJA
''',
    ),
    DemoReceiptTemplate(
      label: 'Struk Kopi Kenangan',
      subtitle: 'Makanan & Minuman - 3 item',
      rawText: '''
KOPI KENANGAN - GRAND INDONESIA
Tanggal: 12-12-2026 10:15
================================
1x Kopi Kenangan Mantan (L)   29.000
1x Matcha Latte Iced          32.000
1x Butter Croissant           24.000
================================
Subtotal                      85.000
PB1 10%                        8.500
TOTAL BAYAR                Rp 93.500
GOPAY                         93.500
''',
    ),
    DemoReceiptTemplate(
      label: 'Struk Apotek Kimia Farma',
      subtitle: 'Kesehatan - 3 item',
      rawText: '''
APOTEK KIMIA FARMA 102
12/12/2026 17:40
--------------------------------
VITAMIN C 1000MG STRIP    2x  48.000
PARACETAMOL 500MG         1x  14.500
MASKER MEDIS 50PCS        1x  35.000
--------------------------------
TOTAL HARGA                   97.500
TUNAI                        100.000
KEMBALIAN                      2.500
''',
    ),
    DemoReceiptTemplate(
      label: 'Bukti ShopeePay KFC',
      subtitle: 'Voucher hemat Rp 38.988',
      rawText: '''
15:15
Rincian Pembayaran
-Rp2.012
Berhasil
Total Penghematan Rp38.988
Rincian Pesanan
Bayar Ke  KFC MEGA MALL A.YANI
Waktu Selesai  12 Des 2026 12:09
Kamu Membayar  Rp2.012
Total Pembelian  Rp41.000
KFC Super Besar 1 Rp12 12...  -Rp38.988
Metode Pembayaran  Saldo ShopeePay
''',
    ),
    DemoReceiptTemplate(
      label: 'ShopeeFood Voucher',
      subtitle: 'Hemat voucher Rp 66.000',
      rawText: '''
11:56
Rincian Pesananmu
Rincian Pesanan
1 x PAKET BAPUT 1  Rp0
Voucher Deals Digunakan  Rp33.000
1 x PAKET BAPUT 1  Rp0
Voucher Deals Digunakan  Rp33.000
Subtotal Pesanan (2 menu)  Rp0
Biaya Pengiriman  Rp5.500
Biaya Layanan  Rp5.000
Paid  Rp10.500
Sudah termasuk pajak
Waktu Pembayaran  14 Des 2026 11:53
Pembayaran  ShopeePay
''',
    ),
  ];

  static const List<String> _knownMerchants = [
    'INDOMARET',
    'ALFAMART',
    'ALFAMIDI',
    'SUPERINDO',
    'HYPERMART',
    'TRANSMART',
    'KOPI KENANGAN',
    'FORE COFFEE',
    'STARBUCKS',
    'JANJI JIWA',
    'MIXUE',
    'HOKBEN',
    'SOLARIA',
    'MCDONALD',
    'KFC',
    'PERTAMINA',
    'SPBU',
    'KIMIA FARMA',
    'APOTEK K24',
    'GUARDIAN',
    'WATSONS',
    'GRAMEDIA',
    'UNIQLO',
    'IKEA',
    'ACE HARDWARE',
    'MR.D.I.Y.',
    'MR.DIY',
    'MR DIY',
    'MINISO',
    'KKV',
  ];

  /// Digital app / food-delivery platforms checked when no physical store header
  /// is present (e.g. phone screenshots of ShopeeFood, GoFood, GrabFood, Tokopedia).
  static const List<(String keyword, String displayName)> _digitalPlatforms = [
    ('shopeefood', 'ShopeeFood'),
    ('shopeepay', 'ShopeeFood'),
    ('gofood', 'GoFood'),
    ('grabfood', 'GrabFood'),
    ('tokopedia', 'Tokopedia'),
    ('shopee', 'Shopee'),
    ('blibli', 'Blibli'),
    ('lazada', 'Lazada'),
  ];

  /// Ordered by priority (highest confidence first).
  static const List<String> _totalKeywords = [
    'kamu membayar',
    'grand total',
    'total pembayaran',
    'total bayar',
    'total incl. ppn',
    'total incl ppn',
    'total inc. ppn',
    'total inc ppn',
    'total incl. tax',
    'total incl tax',
    'total inc. tax',
    'total inc tax',
    'total termasuk ppn',
    'total termasuk pajak',
    'total nett',
    'total net',
    'nett total',
    'total transfer',
    'total transaksi',
    'total pesanan',
    'total belanja',
    'total harga',
    'jumlah bayar',
    'net total',
    'total tagihan',
    'amount due',
    'paid',
    'lunas',
    'dibayar',
    'total :',
    'total:',
    'total ',
    'jumlah transfer',
    'nominal transfer',
    'nilai transaksi',
    'nominal',
    'tagihan',
  ];

  /// Status headers found above hero Rp amounts on Indonesian bank / QRIS
  /// payment proofs (myBCA, BCA Mobile, Livin', BRImo, BNI, SeaBank, Jago, etc.).
  static const List<String> _bankSuccessHeaders = [
    'pembayaran qris berhasil',
    'pembayaran berhasil',
    'transfer berhasil',
    'transaksi berhasil',
    'm-transfer',
    'berhasil',
  ];

  static const List<String> _explicitSavingsKeywords = [
    'total penghematan',
    'anda hemat',
    'total diskon',
    'potongan voucher',
    'diskon member',
    'hemat voucher',
    'diskon voucher',
    'diskon',
    'discount',
    'potongan',
  ];

  /// Context lines that appear immediately below the final paid total on
  /// Indonesian digital receipts (ShopeeFood, GoFood, GrabFood, Tokopedia).
  static const List<String> _belowTotalMarkers = [
    'sudah termasuk pajak',
    'termasuk pajak',
    'sudah termasuk ppn',
    'incl. tax',
    'included tax',
  ];

  static const List<String> _ignoreTotalKeywords = [
    'kembali',
    'kembalian',
    'change',
    'tunai',
    'cash',
    'uang diterima',
    'diskon',
    'discount',
    'hemat',
    'penghematan',
    'potongan',
    'voucher',
    'deals',
    'digunakan',
    'cashback',
    'promo',
    'iklan',
    'subtotal',
    'sub total',
    'total pembelian',
    'ppn included',
    'tax included',
    'vat included',
    'pajak termasuk',
    'ppn',
    'pb1',
    'tax',
    'pajak',
    'poin',
    'point',
    'qty',
    'item',
    'no. pesanan',
    'no pesanan',
    'order id',
    'order sn',
    'transaksi sn',
    'terminal id',
    'merchant pan',
    'customer pan',
    'rrn',
    'no. ref',
    'no ref',
    'kode ref',
    'nomor referensi',
    'referensi',
    'ref ',
    'ref:',
    'lokasi merchant',
    'pengakuisisi',
    'acquirer',
    'dari rekening',
    'no. rekening',
    'no rekening',
    'rekening sumber',
    'biaya admin',
    'biaya transaksi',
    'admin fee',
    'id transaksi',
    'transaction id',
    'virtual account',
    'kode pos',
    'stan',
    'approval',
  ];

  /// Labels used on Indonesian banking / QRIS proofs so we never accidentally
  /// merge the next field label onto a merchant name or mistake metadata for a merchant.
  static const List<String> _bankFieldLabels = [
    'pembayaran ke',
    'bayar ke',
    'transfer ke',
    'dikirim ke',
    'tujuan transfer',
    'nama penerima',
    'penerima',
    'ke rekening',
    'pengakuisisi',
    'nama pengakuisisi',
    'nama penerbit',
    'lokasi merchant',
    'merchant pan',
    'merchant id',
    'merchant criteria',
    'kota merchant',
    'terminal id',
    'dari',
    'dari rekening',
    'rekening sumber',
    'customer pan',
    'rrn',
    'ref',
    'no. ref',
    'no ref',
    'referensi',
    'nomor referensi',
    'bank tujuan',
    'no. rekening',
    'no rekening',
    'metode pembayaran',
    'sumber dana',
    'waktu selesai',
    'waktu transaksi',
    'waktu pembayaran',
    'tanggal',
    'nominal',
    'jumlah transfer',
    'biaya admin',
    'biaya transaksi',
    'total',
    'kamu membayar',
    'berita',
    'catatan',
  ];

  static const Set<String> _bankWatermarkTokens = {
    'bca',
    'mybca',
    'm-bca',
    'bri',
    'brimo',
    'bni',
    'mandiri',
    'livin',
    'bsi',
  };

  /// Non-item lines (promos, vouchers, strikethrough prices, payment stamps, UI chrome).
  static const List<String> _nonItemKeywords = [
    'voucher',
    'deals',
    'digunakan',
    'diskon',
    'discount',
    'hemat',
    'penghematan',
    'potongan',
    'promo',
    'iklan',
    'cashback',
    'paid',
    'lunas',
    'dibayar',
    'kamu membayar',
    'total pembelian',
    'bayar ke',
    'pembayaran ke',
    'transfer ke',
    'penerima',
    'waktu selesai',
    'metode pembayaran',
    'nama pengakuisisi',
    'pengakuisisi',
    'nama penerbit',
    'lokasi merchant',
    'merchant pan',
    'customer pan',
    'terminal id',
    'rrn',
    'no. ref',
    'no ref',
    'referensi',
    'no. rekening',
    'no rekening',
    'dari rekening',
    'virtual account',
    'order sn',
    'transaksi sn',
    'split bill',
    'sudah termasuk',
    'termasuk pajak',
    'subtotal',
    'sub total',
    'rincian pesanan',
    'rincian pembayaran',
    'informasi pesanan',
    'catatan tambahan',
    'no. pesanan',
    'waktu pemesanan',
    'waktu pembayaran',
    'pembayaran',
    'batalkan pesanan',
    'qris',
    'gopay',
    'go-mobile',
    'gomobile',
    'e-wallet',
    'ewallet',
    'ovo',
    'dana',
    'shopeepay',
    'bca',
    'mandiri',
    'ppn',
    'pb1',
    'pajak',
    'kembali',
    'kembalian',
    'tunai',
    'rounding',
    'pembulatan',
    'item(s)',
    'qty(s)',
    'operator',
    'invoice',
    'npwp',
    'customer care',
    'penukaran',
    'whatsapp',
    'email',
    'website',
    'terima kasih',
    'jl.',
    'jalan ',
    'gedung ',
    'lantai ',
    'pt.',
    'tanggal',
    'tgl trans',
    'id transaksi',
    'no handphone',
    'nama konsumen',
    'no referensi',
    'detail bayar',
    'setelah diskon',
    'non tunai',
    'biaya admin',
    'topup',
    'top up',
    's.d.',
  ];

  static const List<String> _uiChromeHeaders = [
    'rincian pesananmu',
    'rincian pesanan',
    'rincian pembayaran',
    'detail pesanan',
    'detail transaksi',
    'bukti pembayaran',
    'lihat bukti transaksi',
    'informasi pesanan',
    'batalkan pesanan',
    'berhasil',
    'total penghematan',
    'voucher diskon',
    'paket hemat',
    'iklan',
    'ubah',
    'salin',
    'tidak ada',
    'pembayaran qris berhasil',
    'pembayaran berhasil',
    'transfer berhasil',
    'transaksi berhasil',
    'm-transfer',
    'pengakuisisi',
    'lokasi merchant',
    'merchant pan',
    'customer pan',
    'terminal id',
  ];

  static const Map<String, int> _indonesianMonths = {
    'jan': 1,
    'januari': 1,
    'feb': 2,
    'februari': 2,
    'mar': 3,
    'maret': 3,
    'apr': 4,
    'april': 4,
    'mei': 5,
    'may': 5,
    'jun': 6,
    'juni': 6,
    'jul': 7,
    'juli': 7,
    'agu': 8,
    'ags': 8,
    'agustus': 8,
    'aug': 8,
    'sep': 9,
    'sept': 9,
    'september': 9,
    'okt': 10,
    'oct': 10,
    'oktober': 10,
    'nov': 11,
    'november': 11,
    'des': 12,
    'dec': 12,
    'desember': 12,
  };

  static ReceiptScanResult parse(
    String rawText, {
    String? imagePath,
    bool isSimulated = false,
    List<KnownMerchant> known = const [],
    DateTime? now,
  }) => parseReadings(
    [
      [
        for (final line in rawText.split('\n'))
          ReceiptRow(text: line, height: 0),
      ],
    ],
    imagePath: imagePath,
    isSimulated: isSimulated,
    known: known,
    now: now,
  );

  /// Tampilan aplikasi: bukti bayar, transfer, dan pesanan antar. Susunannya
  /// berbeda dari struk kasir, jadi dibaca dengan aturannya sendiri.
  static final _appScreenPattern = RegExp(
    r'(rincian (?:pesanan|pembayaran|transaksi)|detail (?:pesanan|transaksi)|'
    r'kamu membayar|bayar ke\b|pembayaran ke\b|transfer ke\b|dikirim ke\b|'
    r'penerima|m-transfer|bukti (?:pembayaran|transfer|transaksi)|'
    r'(?:pembayaran|transfer|transaksi)(?: qris)? berhasil|no\. pesanan|'
    r'sudah termasuk pajak|bi-?fast|merchant pan|biaya pengiriman)',
  );

  /// Menggabungkan beberapa hasil baca dari foto yang sama menjadi satu hasil.
  /// Hasil pertama dianggap yang paling asli.
  static ReceiptScanResult parseReadings(
    List<List<ReceiptRow>> readings, {
    String? imagePath,
    bool isSimulated = false,
    List<KnownMerchant> known = const [],
    DateTime? now,
  }) {
    final cleaned = [
      for (final rows in readings) _Reading.from(rows),
    ].where((r) => r.lines.isNotEmpty).toList();
    if (cleaned.isEmpty) cleaned.add(_Reading.from(const []));

    final first = cleaned.first;
    final isAppScreen = cleaned.any((r) => _appScreenPattern.hasMatch(r.lower));
    if (isAppScreen || cleaned.any((r) => _isTopUpReceipt(r.lower))) {
      // Tampilan layar tajam sejak awal; hasil tambahan hanya dipakai kalau
      // hasil pertamanya tidak menemukan nominal.
      final results = [
        for (final reading in cleaned)
          _parseAppScreen(
            reading,
            imagePath: imagePath,
            isSimulated: isSimulated,
          ),
      ];
      return results.reduce(
        (a, b) =>
            b.totalAmount > 0 && b.confidence > a.confidence + 0.1 ? b : a,
      );
    }
    return _parsePrintedReceipt(
      cleaned,
      first,
      imagePath: imagePath,
      isSimulated: isSimulated,
      known: known,
      now: now ?? DateTime.now(),
    );
  }

  static ReceiptScanResult _parsePrintedReceipt(
    List<_Reading> readings,
    _Reading first, {
    required String? imagePath,
    required bool isSimulated,
    required List<KnownMerchant> known,
    required DateTime now,
  }) {
    final itemLists = [
      for (final reading in readings) ReceiptItemReader.read(reading.lines),
    ];
    double sumOf(List<ReceiptLineItem> items) =>
        items.fold(0, (sum, item) => sum + item.price);

    final figures = [
      for (final reading in readings)
        ReceiptTotalFinder.figuresIn(reading.lines),
    ];
    final total = ReceiptTotalFinder.find(
      figures,
      itemSums: {
        for (final items in itemLists)
          if (items.isNotEmpty) (sum: sumOf(items), count: items.length),
      }.toList(),
    );

    var amount = total?.amount ?? 0;
    var check = total?.check ?? ReceiptTotalCheck.guessed;
    final fullest = itemLists.reduce((a, b) => b.length > a.length ? b : a);
    if (check == ReceiptTotalCheck.guessed && fullest.isNotEmpty) {
      // Tanpa label total, jumlah barang lebih bisa dipercaya daripada angka
      // terbesar. Kalau ada angka tercetak yang hampir sama, itulah totalnya.
      final sum = sumOf(fullest);
      amount = [amount, ...?total?.alternatives].firstWhere(
        (value) =>
            value != sum && value % 50 == 0 && (value - sum).abs() < sum * 0.01,
        orElse: () => sum,
      );
    }

    // Hasil baca yang barangnya pas dengan total paling bisa dipercaya.
    var base = 0;
    var bestFit = double.negativeInfinity;
    for (var i = 0; i < readings.length; i++) {
      final sum = sumOf(itemLists[i]);
      final off = amount <= 0 ? 1.0 : ((sum - amount).abs() / amount);
      final fit =
          (off < 0.002
              ? 10.0
              : off < 0.25
              ? 3.0
              : 0.0) +
          itemLists[i].length.clamp(0, 20) * 0.1 -
          i * 0.05;
      if (fit > bestFit) {
        bestFit = fit;
        base = i;
      }
    }
    final items = itemLists[base];
    final text = readings[base].text;

    final names = [
      for (final reading in readings)
        ?ReceiptHeaderReader.merchant(reading.rows, known: known),
    ];
    ReceiptMerchant? merchant;
    var bestCertainty = double.negativeInfinity;
    for (final name in names) {
      // Nama yang terbaca sama di lebih dari satu hasil lebih bisa dipercaya.
      final echoes = names.where((n) => n.name == name.name).length - 1;
      final certainty = name.certainty + echoes * 0.6;
      if (certainty > bestCertainty + 0.2) {
        merchant = name;
        bestCertainty = certainty;
      }
    }
    DateTime? date;
    for (final reading in [readings[base], ...readings]) {
      date ??= ReceiptHeaderReader.date(reading.lines, now);
    }

    var discount = 0.0;
    for (final reading in [readings[base], ...readings]) {
      discount = _extractDiscountSavings(reading.lines, amount);
      if (discount > 0) break;
    }
    if (discount <= 0) {
      // Potongan dengan label singkat, misalnya "Disc 10%   15.000".
      discount = figures[base]
          .where((f) => f.kind == ReceiptLineKind.discount)
          .fold(0, (most, f) => f.amount > most ? f.amount : most);
      if (discount > 0 && discount >= amount * 9) discount = 0;
    }
    WalletType? source;
    for (final reading in readings) {
      source ??= _detectSourceWalletType(reading.lines, reading.lower, false);
    }

    final name = merchant?.name ?? 'Struk Belanja';
    final alternatives = [
      for (final value in total?.alternatives ?? const <double>[])
        if (value != amount) value,
    ];
    return ReceiptScanResult(
      merchant: name,
      totalAmount: amount,
      discountAmount: discount,
      categoryId:
          merchant?.categoryId ??
          CategoryCatalog.inferCategoryFromText(text, merchant: name),
      detectedDate: date ?? now,
      items: items,
      rawText: text,
      confidence:
          ((check.isProven
                      ? 0.8
                      : check == ReceiptTotalCheck.labelled
                      ? 0.65
                      : 0.4) +
                  (items.isNotEmpty ? 0.1 : 0) +
                  (merchant != null ? 0.08 : 0))
              .clamp(0.35, 0.99),
      totalCheck: check,
      alternativeTotals: alternatives,
      isMerchantRecognized: (merchant?.certainty ?? 0) >= 9,
      suggestedSourceWalletType: source,
      imagePath: imagePath,
      isSimulated: isSimulated,
    );
  }

  static ReceiptScanResult _parseAppScreen(
    _Reading reading, {
    required String? imagePath,
    required bool isSimulated,
  }) {
    final rawText = reading.text;
    final lines = reading.lines;

    final lowerFull = rawText.toLowerCase();
    final isTopUp = _isTopUpReceipt(lowerFull);
    final items = isTopUp ? const <ReceiptLineItem>[] : _extractLineItems(lines);
    final rawMerchant = _extractMerchant(lines, rawText, items);
    final detectedDate = _extractDate(rawText) ?? DateTime.now();
    final totalResult = _extractTotal(lines, items);
    final discountAmount = _extractDiscountSavings(lines, totalResult.amount);
    final adminFee = isTopUp ? _extractAdminFee(lines) : 0.0;
    final nominalAmount = isTopUp ? _extractNominalAmount(lines) : 0.0;

    final double resolvedAmount;
    final double resolvedAdminFee;
    if (isTopUp && nominalAmount > 0) {
      resolvedAmount = nominalAmount;
      if (adminFee > 0) {
        resolvedAdminFee = adminFee;
      } else if (totalResult.amount > nominalAmount &&
          (totalResult.amount - nominalAmount) <= 50000) {
        resolvedAdminFee = totalResult.amount - nominalAmount;
      } else {
        resolvedAdminFee = 0;
      }
    } else {
      resolvedAmount = totalResult.amount;
      resolvedAdminFee = adminFee;
    }

    final destInfo = isTopUp ? _detectTopUpDestination(lowerFull) : null;
    final sourceWalletType = _detectSourceWalletType(lines, lowerFull, isTopUp);

    final merchant = isTopUp
        ? _formatTopUpTitle(
            lowerFull: lowerFull,
            rawMerchant: rawMerchant,
            destinationHint: destInfo?.hint,
          )
        : rawMerchant;

    final categoryId = isTopUp
        ? 'other_expense'
        : CategoryCatalog.inferCategoryFromText(
            rawText,
            merchant: merchant,
          );

    double confidence = 0.45;
    if (totalResult.fromKeyword || nominalAmount > 0) confidence += 0.35;
    if (items.isNotEmpty || isTopUp) confidence += 0.12;
    if (merchant != 'Struk Belanja') confidence += 0.08;

    return ReceiptScanResult(
      merchant: merchant,
      totalAmount: resolvedAmount,
      discountAmount: discountAmount,
      adminFee: resolvedAdminFee,
      categoryId: categoryId,
      detectedDate: detectedDate,
      items: items,
      rawText: rawText,
      confidence: confidence.clamp(0.35, 0.99),
      totalCheck: totalResult.fromKeyword || nominalAmount > 0
          ? ReceiptTotalCheck.labelled
          : ReceiptTotalCheck.guessed,
      detectedType:
          isTopUp ? TransactionType.transfer : TransactionType.expense,
      suggestedSourceWalletType: sourceWalletType,
      suggestedDestinationWalletType: destInfo?.type,
      suggestedDestinationHint: destInfo?.hint,
      imagePath: imagePath,
      isSimulated: isSimulated,
      isAppScreen: true,
    );
  }

  static bool _isTopUpReceipt(String lowerFull) {
    return RegExp(
      r'(top\s*[\-_]?\s*up|isi\s+saldo|pengisian\s+saldo|setor\s+tunai|cash\s*[\-_]?\s*in|\bbi\s+snap\b|\bva\s+(?:dana|gopay|ovo|shopeepay|linkaja)\b)',
      caseSensitive: false,
    ).hasMatch(lowerFull);
  }

  static ({String? hint, WalletType type}) _detectTopUpDestination(
    String lowerFull,
  ) {
    // Strip "sumber dana" so generic funding-source labels don't false-match DANA.
    final cleaned = lowerFull.replaceAll('sumber dana', '');

    if (RegExp(r'\bdana\b').hasMatch(cleaned)) {
      return (hint: 'DANA', type: WalletType.ewallet);
    }
    if (cleaned.contains('gopay') || cleaned.contains('go-pay')) {
      return (hint: 'GoPay', type: WalletType.ewallet);
    }
    if (cleaned.contains('shopeepay') || cleaned.contains('shopee pay')) {
      return (hint: 'ShopeePay', type: WalletType.ewallet);
    }
    if (RegExp(r'\bovo\b').hasMatch(cleaned)) {
      return (hint: 'OVO', type: WalletType.ewallet);
    }
    if (cleaned.contains('linkaja') || cleaned.contains('link aja')) {
      return (hint: 'LinkAja', type: WalletType.ewallet);
    }
    if (cleaned.contains('astrapay')) {
      return (hint: 'AstraPay', type: WalletType.ewallet);
    }
    if (cleaned.contains('isaku') || cleaned.contains('i.saku')) {
      return (hint: 'i.saku', type: WalletType.ewallet);
    }
    if (cleaned.contains('flazz')) {
      return (hint: 'Flazz', type: WalletType.ewallet);
    }
    if (cleaned.contains('e-money') || cleaned.contains('emoney')) {
      return (hint: 'e-Money', type: WalletType.ewallet);
    }
    if (cleaned.contains('brizzi')) {
      return (hint: 'BRIZZI', type: WalletType.ewallet);
    }
    if (cleaned.contains('setor tunai')) {
      return (hint: null, type: WalletType.bank);
    }
    return (hint: null, type: WalletType.ewallet);
  }

  static bool _hasExplicitZeroAmount(String line) {
    return RegExp(
      r'(?:(?:rp\.?|idr)\s*0(?:[.,]00)?(?:\s*,-)?|[:\s]\s*0(?:[.,]00)?(?:\s*,-)?)\s*$',
      caseSensitive: false,
    ).hasMatch(line.trim());
  }

  static WalletType? _detectSourceWalletType(
    List<String> lines,
    String lowerFull,
    bool isTopUp,
  ) {
    // 1. Check explicit cash payment lines (e.g. "TUNAI : Rp.100.000,-")
    for (var i = 0; i < lines.length; i++) {
      final lower = lines[i].toLowerCase();
      final isNonCashLine =
          lower.contains('non tunai') || lower.contains('non-tunai');
      if (!isNonCashLine &&
          (RegExp(r'\btunai\b').hasMatch(lower) ||
              (RegExp(r'\bcash\b').hasMatch(lower) &&
                  !lower.contains('cashback') &&
                  !lower.contains('cash in')))) {
        if (_hasExplicitZeroAmount(lines[i])) continue;
        var amts = extractAmountsFromLine(lines[i]);
        if (amts.isEmpty && i + 1 < lines.length) {
          amts = extractAmountsFromLine(lines[i + 1]);
        }
        if (amts.isNotEmpty && amts.last > 0) {
          return WalletType.cash;
        }
      }
      if (isNonCashLine) {
        if (_hasExplicitZeroAmount(lines[i])) continue;
        var amts = extractAmountsFromLine(lines[i]);
        if (amts.isEmpty && i + 1 < lines.length) {
          amts = extractAmountsFromLine(lines[i + 1]);
        }
        if (amts.isNotEmpty && amts.last > 0) {
          return WalletType.bank;
        }
      }
    }

    if (lowerFull.contains('setor tunai')) {
      return WalletType.cash;
    }

    // 2. Check bank funding channels (m-BCA, myBCA, BRImo, Livin', Debit, Rekening)
    if (RegExp(
      r'\b(mybca|m-bca|m-transfer|brimo|livin|dari rekening|rekening sumber|kartu debit|debit)\b',
    ).hasMatch(lowerFull)) {
      return WalletType.bank;
    }

    // 3. On non-topup receipts, detect e-wallet payment method
    if (!isTopUp &&
        RegExp(
          r'(saldo shopeepay|saldo gopay|saldo dana|saldo ovo|go-mobile|e-wallet|ewallet)',
        ).hasMatch(lowerFull)) {
      return WalletType.ewallet;
    }

    return null;
  }

  static double _extractAdminFee(List<String> lines) {
    for (var i = 0; i < lines.length; i++) {
      final lower = lines[i].toLowerCase();
      if (lower.contains('biaya admin') ||
          lower.contains('admin fee') ||
          lower.contains('biaya transaksi')) {
        if (_hasExplicitZeroAmount(lines[i])) return 0;
        var amts = extractAmountsFromLine(lines[i]);
        if (amts.isEmpty && i + 1 < lines.length) {
          final nextLower = lines[i + 1].toLowerCase();
          if (!nextLower.contains('total')) {
            amts = extractAmountsFromLine(lines[i + 1]);
          }
        }
        if (amts.isNotEmpty && amts.last > 0) {
          return amts.last;
        }
      }
    }
    return 0;
  }

  static double _extractNominalAmount(List<String> lines) {
    for (var i = 0; i < lines.length; i++) {
      final lower = lines[i].toLowerCase();
      if (lower.contains('nominal') && !lower.contains('total')) {
        var amts = extractAmountsFromLine(lines[i]);
        if (amts.isEmpty && i + 1 < lines.length) {
          final nextLower = lines[i + 1].toLowerCase();
          if (!nextLower.contains('biaya') && !nextLower.contains('total')) {
            amts = extractAmountsFromLine(lines[i + 1]);
          }
        }
        if (amts.isNotEmpty && amts.last > 0) {
          return amts.last;
        }
      }
    }
    return 0;
  }

  static String _formatTopUpTitle({
    required String lowerFull,
    required String rawMerchant,
    required String? destinationHint,
  }) {
    String? channel;
    if (lowerFull.contains('alfamart')) {
      channel = 'Alfamart';
    } else if (lowerFull.contains('alfamidi')) {
      channel = 'Alfamidi';
    } else if (lowerFull.contains('indomaret')) {
      channel = 'Indomaret';
    } else if (lowerFull.contains('lawson')) {
      channel = 'Lawson';
    } else if (lowerFull.contains('atm')) {
      channel = 'ATM';
    }

    if (lowerFull.contains('setor tunai')) {
      return channel != null ? 'Setor Tunai - $channel' : 'Setor Tunai';
    }
    if (destinationHint != null) {
      return channel != null
          ? 'Top Up $destinationHint - $channel'
          : 'Top Up $destinationHint';
    }
    if (channel != null) {
      return 'Top Up Saldo - $channel';
    }
    if (rawMerchant != 'Struk Belanja' &&
        !rawMerchant.toLowerCase().contains('top up') &&
        !rawMerchant.toLowerCase().contains('topup')) {
      return 'Top Up - $rawMerchant';
    }
    return 'Top Up Saldo';
  }

  /// Strips standalone background watermark lines (e.g. tiled "BCA" logos on
  /// myBCA / BCA Mobile proofs) and inline watermark fragments separated by
  /// wide column gaps without touching real phrases like "QRIS BCA" or "Bank BCA".
  static String _stripWatermarkNoise(String rawLine) {
    var line = rawLine.trim();
    if (line.isEmpty) return '';
    if (_bankWatermarkTokens.contains(line.toLowerCase())) {
      return '';
    }
    // Remove isolated watermark chunks separated by 2+ spaces (from ML Kit row joining)
    final chunks = line
        .split(RegExp(r'\s{2,}'))
        .map((c) => c.trim())
        .where((c) => c.isNotEmpty && !_bankWatermarkTokens.contains(c.toLowerCase()))
        .toList();
    if (chunks.isEmpty) return '';
    return chunks.join('  ');
  }

  static bool _isBankFieldLabel(String line) {
    final lower = line.trim().toLowerCase().replaceAll(RegExp(r'[:\-]+$'), '').trim();
    if (lower.isEmpty) return false;
    return _bankFieldLabels.any(
      (label) => lower == label || lower.startsWith('$label ') || lower.startsWith('$label:'),
    );
  }

  /// Extracts voucher / coupon / member discount savings from physical receipts
  /// and digital payment proofs (ShopeePay "Total Penghematan", ShopeeFood
  /// "Voucher Deals Digunakan Rp33.000", Indomaret "DISKON MEMBER -5.000", or
  /// the difference between "Total Pembelian" and "Kamu Membayar").
  static double _extractDiscountSavings(List<String> lines, double paidTotal) {
    // 1. Highest priority: explicit "Total Penghematan" / "Anda Hemat" summary line
    for (var i = 0; i < lines.length; i++) {
      final lower = lines[i].toLowerCase();
      if (lower.contains('iklan') ||
          lower.contains('s.d.') ||
          lower.contains('setelah diskon') ||
          lower.contains('after discount')) {
        continue;
      }
      if (lower.contains('total penghematan') ||
          lower.contains('anda hemat') ||
          lower.contains('hemat voucher') ||
          lower.contains('total diskon')) {
        if (_hasExplicitZeroAmount(lines[i])) return 0;
        var amts = extractAmountsFromLine(lines[i]);
        if (amts.isEmpty && i + 1 < lines.length) {
          final nextLower = lines[i + 1].toLowerCase();
          if (!nextLower.contains('setelah diskon') &&
              !nextLower.contains('after discount') &&
              !nextLower.contains('total')) {
            amts = extractAmountsFromLine(lines[i + 1]);
          }
        }
        if (amts.isNotEmpty) return amts.last;
      }
    }

    // 2. Sum per-item voucher strikethrough lines (e.g. ShopeeFood
    //    "Voucher Deals Digunakan  Rp33.000")
    double voucherDealsSum = 0;
    for (var i = 0; i < lines.length; i++) {
      final lower = lines[i].toLowerCase();
      if (lower.contains('iklan') || lower.contains('s.d.')) continue;
      if (lower.contains('voucher deals digunakan') ||
          (lower.contains('voucher') && lower.contains('digunakan'))) {
        final amts = extractAmountsFromLine(lines[i]);
        if (amts.isNotEmpty) {
          voucherDealsSum += amts.last;
        } else if (i + 1 < lines.length) {
          final nextAmts = extractAmountsFromLine(lines[i + 1]);
          if (nextAmts.isNotEmpty &&
              !lines[i + 1].toLowerCase().contains('subtotal')) {
            voucherDealsSum += nextAmts.last;
          }
        }
      }
    }
    if (voucherDealsSum > 0) return voucherDealsSum;

    // 3. Explicit discount / deduction lines ("DISKON MEMBER -5.000", "Potongan Voucher")
    double explicitDiscountSum = 0;
    for (final line in lines) {
      final lower = line.toLowerCase();
      if (lower.contains('iklan') ||
          lower.contains('s.d.') ||
          lower.contains('paket hemat') ||
          lower.contains('setelah diskon') ||
          lower.contains('after discount')) {
        continue;
      }
      if (_explicitSavingsKeywords.any(lower.contains)) {
        final amts = extractAmountsFromLine(line);
        if (amts.isNotEmpty) {
          explicitDiscountSum += amts.last;
        }
      }
    }
    if (explicitDiscountSum > 0) return explicitDiscountSum;

    // 4. Difference between "Total Pembelian" (original) and actual paidTotal
    //    (e.g. ShopeePay: Total Pembelian Rp41.000, Kamu Membayar Rp2.012 -> Rp38.988)
    for (var i = 0; i < lines.length; i++) {
      final lower = lines[i].toLowerCase();
      if (lower.contains('total pembelian')) {
        var amts = extractAmountsFromLine(lines[i]);
        if (amts.isEmpty && i + 1 < lines.length) {
          amts = extractAmountsFromLine(lines[i + 1]);
        }
        if (amts.isNotEmpty && paidTotal > 0 && amts.last > paidTotal) {
          return amts.last - paidTotal;
        }
      }
    }

    // 5. Standalone negative Rp discount line (e.g. "KFC Super Besar ... -Rp38.988")
    //    excluding the top payment header "-Rp2.012"
    double negativePromoSum = 0;
    for (final line in lines) {
      final negMatch = RegExp(
        r'-\s*Rp\.?\s*(\d{1,3}(?:[.,]\d{3})+|\d{4,7})\b',
        caseSensitive: false,
      ).firstMatch(line);
      if (negMatch != null) {
        final parsed = parseRupiahToken(negMatch.group(1)!);
        if (parsed != null &&
            parsed >= 500 &&
            (paidTotal <= 0 || (parsed - paidTotal).abs() > 1)) {
          negativePromoSum += parsed;
        }
      }
    }
    return negativePromoSum;
  }

  static bool _isPhoneStatusBarOrNoise(String line) {
    final clean = line.trim();
    if (clean.length < 3) return true;
    // Phone clock / signal / battery status bar (e.g. "11:56", "11:56 4 0", "12:00 82%")
    if (RegExp(r'^\d{1,2}[:.]\d{2}\b').hasMatch(clean)) return true;
    // Separator lines
    if (RegExp(r'^[\-=\*\.|_]+$').hasMatch(clean)) return true;
    // Pure numbers / percentages / short symbols (e.g. "82", "54%", "45RB", "50RB")
    if (RegExp(r'^[\d\s.,:%/+]+(?:rb|k|kb/s|mb/s|4g|5g|lte)?$',
            caseSensitive: false)
        .hasMatch(clean)) {
      return true;
    }
    // Mostly digits (> 60% digits)
    final digitCount = RegExp(r'\d').allMatches(clean).length;
    final letterCount = RegExp(r'[A-Za-z]').allMatches(clean).length;
    if (letterCount < 3 || digitCount > letterCount * 1.5) return true;
    return false;
  }

  static String _extractMerchant(
    List<String> lines,
    String fullText,
    List<ReceiptLineItem> items,
  ) {
    final lowerFull = fullText.toLowerCase();

    // 0. Explicit recipient / merchant labels on Indonesian bank & QRIS proofs:
    //    myBCA/BCA Mobile ("Pembayaran ke", "Penerima", "Transfer ke"),
    //    ShopeePay/DANA ("Bayar Ke"), QRIS ("Nama Merchant", "Merchant" —
    //    explicitly excluding "Merchant PAN", "Lokasi Merchant", "Merchant ID").
    final recipientLabelPattern = RegExp(
      r'^(pembayaran ke|bayar ke|transfer ke|dikirim ke|tujuan transfer|nama penerima|penerima|nama merchant|merchant name|merchant)(?:\s*[:\-])?(?:\s+(.*))?$',
      caseSensitive: false,
    );

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      final lower = line.toLowerCase();

      // Never treat technical QRIS metadata as a merchant name
      if (lower.startsWith('merchant pan') ||
          lower.startsWith('merchant id') ||
          lower.startsWith('merchant criteria') ||
          lower.startsWith('lokasi merchant') ||
          lower.startsWith('kota merchant') ||
          lower.startsWith('kode merchant')) {
        continue;
      }

      final match = recipientLabelPattern.firstMatch(line);
      if (match == null) continue;

      var extracted = (match.group(2) ?? '').trim();
      extracted = extracted.replaceAll(RegExp(r'^[:\-]\s*'), '').trim();

      if (extracted.isEmpty) {
        // Case A: Label on its own line, value directly below
        // Case B: Column-split OCR (all N labels stacked, followed by N values)
        var consecutiveLabels = 1;
        while (i + consecutiveLabels < lines.length &&
            _isBankFieldLabel(lines[i + consecutiveLabels])) {
          consecutiveLabels++;
        }

        if (consecutiveLabels >= 2 && i + consecutiveLabels < lines.length) {
          final colCandidate = lines[i + consecutiveLabels].trim();
          if (colCandidate.isNotEmpty &&
              !_isBankFieldLabel(colCandidate) &&
              !_isPhoneStatusBarOrNoise(colCandidate)) {
            extracted = colCandidate;
          }
        } else if (i + 1 < lines.length) {
          final next = lines[i + 1].trim();
          if (next.isNotEmpty &&
              !_isBankFieldLabel(next) &&
              !_isPhoneStatusBarOrNoise(next)) {
            extracted = next;
          }
        }
      } else if (i + 1 < lines.length) {
        // Append continuation line ONLY if it's clearly a wrapped name fragment
        // (e.g. "Bayar Ke  KFC MEGA MALL" + "\nA.YANI") and NOT another field label!
        final next = lines[i + 1].trim();
        final nextLower = next.toLowerCase();
        if (next.isNotEmpty &&
            next.length <= 24 &&
            !_isBankFieldLabel(next) &&
            !_bankWatermarkTokens.contains(nextLower) &&
            !_uiChromeHeaders.any(nextLower.contains) &&
            !RegExp(r'^(?:rp\.?|idr|\d)', caseSensitive: false).hasMatch(next) &&
            !_isPhoneStatusBarOrNoise(next)) {
          extracted = '$extracted $next';
        }
      }

      // Clean stray watermark prefixes/suffixes and verify it's not a pure numeric ID / PAN
      extracted = extracted
          .replaceAll(RegExp(r'^(?:bca|mybca)\s+', caseSensitive: false), '')
          .replaceAll(RegExp(r'\s+(?:bca|mybca)$', caseSensitive: false), '')
          .replaceAll(RegExp(r'[^a-zA-Z0-9\s\-&.,]'), '')
          .replaceAll(RegExp(r'\s{2,}'), ' ')
          .trim();

      if (extracted.length >= 2 &&
          !RegExp(r'^(?:pan\s*)?\d{6,}$', caseSensitive: false)
              .hasMatch(extracted)) {
        return _toTitleCase(extracted);
      }
    }

    // 0b. Classic BCA Mobile m-Transfer layout:
    //     m-Transfer / BERHASIL / 14/12 21:17:59 / 0123456789 / BUDI SANTOSO / Rp. 150.000,00
    if (lowerFull.contains('m-transfer')) {
      for (var i = 0; i < lines.length - 1; i++) {
        if (RegExp(r'^\d{8,16}$').hasMatch(lines[i].trim())) {
          final candidate = lines[i + 1].trim();
          if (candidate.length >= 3 &&
              !_isPhoneStatusBarOrNoise(candidate) &&
              !_isBankFieldLabel(candidate) &&
              !RegExp(r'^(?:rp\.?|idr)', caseSensitive: false)
                  .hasMatch(candidate)) {
            return _toTitleCase(candidate);
          }
        }
      }
    }

    // Detect digital app screenshots first so embedded banner ads (e.g. KFC ad
    // inside ShopeeFood) don't hijack the merchant name!
    final isOrderScreenshot = lowerFull.contains('rincian pesanan') ||
        lowerFull.contains('no. pesanan') ||
        lowerFull.contains('biaya pengiriman') ||
        lowerFull.contains('biaya layanan');

    if (isOrderScreenshot) {
      for (final (kw, display) in _digitalPlatforms) {
        if (lowerFull.contains(kw)) {
          // Prefer combining platform + first real non-fee menu item when available
          final firstMenu = items.where((item) {
            final l = item.name.toLowerCase();
            return !l.contains('biaya') && !l.contains('ongkir');
          }).firstOrNull;
          if (firstMenu != null && firstMenu.name.length <= 24) {
            return '$display - ${firstMenu.name}';
          }
          return display;
        }
      }
    }

    final upperFull = fullText.toUpperCase();
    for (final brand in _knownMerchants) {
      if (upperFull.contains(brand)) {
        for (final line in lines.take(6)) {
          if (line.toUpperCase().contains(brand) &&
              !_isPhoneStatusBarOrNoise(line)) {
            return _toTitleCase(
              line.replaceAll(RegExp(r'[^a-zA-Z0-9\s\-&.]'), '').trim(),
            );
          }
        }
        return _toTitleCase(brand);
      }
    }

    // Fallback digital platform detection
    for (final (kw, display) in _digitalPlatforms) {
      if (lowerFull.contains(kw)) return display;
    }

    for (final line in lines.take(6)) {
      final clean = line.trim();
      final lower = clean.toLowerCase();
      if (_isPhoneStatusBarOrNoise(clean)) continue;
      if (_uiChromeHeaders.any((h) => lower.contains(h))) continue;
      if (lower.startsWith('jl.') ||
          lower.startsWith('jalan ') ||
          lower.startsWith('npwp') ||
          lower.startsWith('telp') ||
          lower.startsWith('no.') ||
          lower.contains('tanggal') ||
          lower.contains('voucher') ||
          lower.contains('diskon')) {
        continue;
      }
      if (RegExp(r'^\d{1,2}[/\-\.]\d{1,2}').hasMatch(clean)) continue;
      return _toTitleCase(clean);
    }

    return 'Struk Belanja';
  }

  static DateTime? _extractDate(String rawText) {
    // Pattern 1: Indonesian named month e.g. "14 Des 2026 11:53" or "14 Desember 2026"
    for (final namedMonth in RegExp(
      r'\b(\d{1,2})\s+([A-Za-z]{3,9})\s+(20\d{2})(?:\s+(\d{1,2})[:.](\d{2}))?\b',
    ).allMatches(rawText)) {
      final d = int.tryParse(namedMonth.group(1)!);
      final mName = namedMonth.group(2)!.toLowerCase();
      final m = _indonesianMonths[mName];
      final y = int.tryParse(namedMonth.group(3)!);
      final hh = int.tryParse(namedMonth.group(4) ?? '') ?? DateTime.now().hour;
      final mm =
          int.tryParse(namedMonth.group(5) ?? '') ?? DateTime.now().minute;
      if (d != null && m != null && y != null && d >= 1 && d <= 31) {
        return DateTime(y, m, d, hh.clamp(0, 23), mm.clamp(0, 59));
      }
    }

    // Pattern 2: DD/MM/YYYY or DD-MM-YY with optional time ("14/12/2026 - 21:17:59 WIB",
    //            "16-12-26 20:55"). Iterates all matches and requires 2-digit or 20xx
    //            year so SKU pack ratios like "10/60/240" never hijack date parsing.
    for (final dmy in RegExp(
      r'\b(\d{1,2})[/\-](\d{1,2})[/\-](20\d{2}|\d{2})(?!\d)(?:\s*[-,]?\s*(\d{1,2})[:.](\d{2})(?:[:.]\d{2})?)?\b',
    ).allMatches(rawText)) {
      final d = int.tryParse(dmy.group(1)!);
      final m = int.tryParse(dmy.group(2)!);
      var y = int.tryParse(dmy.group(3)!);
      final hh = int.tryParse(dmy.group(4) ?? '') ?? DateTime.now().hour;
      final mm = int.tryParse(dmy.group(5) ?? '') ?? DateTime.now().minute;
      if (d != null && m != null && y != null) {
        if (y < 100) y += 2000;
        if (y >= 2000 && y <= 2099 && m >= 1 && m <= 12 && d >= 1 && d <= 31) {
          return DateTime(y, m, d, hh.clamp(0, 23), mm.clamp(0, 59));
        }
      }
    }

    // Pattern 3: YYYY-MM-DD
    for (final ymd
        in RegExp(r'\b(20\d{2})[/\-](\d{1,2})[/\-](\d{1,2})\b').allMatches(rawText)) {
      final y = int.tryParse(ymd.group(1)!);
      final m = int.tryParse(ymd.group(2)!);
      final d = int.tryParse(ymd.group(3)!);
      if (d != null &&
          m != null &&
          y != null &&
          m >= 1 &&
          m <= 12 &&
          d >= 1 &&
          d <= 31) {
        return DateTime(y, m, d);
      }
    }

    // Pattern 4: Classic BCA Mobile m-Transfer "DD/MM HH:mm:ss" (without year)
    for (final dmTime in RegExp(
      r'\b(\d{1,2})/(\d{1,2})\s+(\d{1,2}):(\d{2})(?::\d{2})?\b',
    ).allMatches(rawText)) {
      final d = int.tryParse(dmTime.group(1)!);
      final m = int.tryParse(dmTime.group(2)!);
      final hh = int.tryParse(dmTime.group(3)!);
      final mm = int.tryParse(dmTime.group(4)!);
      if (d != null &&
          m != null &&
          hh != null &&
          mm != null &&
          m >= 1 &&
          m <= 12 &&
          d >= 1 &&
          d <= 31) {
        return DateTime(
          DateTime.now().year,
          m,
          d,
          hh.clamp(0, 23),
          mm.clamp(0, 59),
        );
      }
    }

    return null;
  }

  static bool _isExplicitTotalLine(String lower) {
    if (lower.contains('ppn included') ||
        lower.contains('tax included') ||
        lower.contains('vat included') ||
        lower.contains('pajak termasuk') ||
        lower.contains('subtotal') ||
        lower.contains('sub total') ||
        lower.contains('total pembelian') ||
        lower.contains('total penghematan') ||
        lower.contains('total diskon') ||
        lower.contains('total hemat')) {
      return false;
    }
    return lower.contains('grand total') ||
        lower.contains('total bayar') ||
        lower.contains('total pembayaran') ||
        lower.contains('total pesanan') ||
        lower.contains('total incl') ||
        lower.contains('total inc.') ||
        lower.contains('total inc ') ||
        lower.contains('total termasuk') ||
        lower.contains('total nett') ||
        lower.contains('total net') ||
        lower.contains('nett total') ||
        lower.contains('net total');
  }

  static bool _isStandaloneCurrencyLine(String line) {
    return RegExp(
      r'^\s*-?\s*(?:Rp\.?|IDR)\s*-?\s*\d{1,3}(?:[.,]\d{3})+(?:[.,]\d{2})?\s*$',
      caseSensitive: false,
    ).hasMatch(line);
  }

  static ({double amount, bool fromKeyword}) _extractTotal(
    List<String> lines,
    List<ReceiptLineItem> items,
  ) {
    // 1. Check context marker directly below final total (e.g. "Sudah termasuk pajak")
    //    ShopeeFood / GoFood / GrabFood place the exact final paid total directly
    //    above "Sudah termasuk pajak".
    for (var i = 0; i < lines.length; i++) {
      final lower = lines[i].toLowerCase();
      if (_belowTotalMarkers.any((m) => lower.contains(m))) {
        final sameLine = extractAmountsFromLine(lines[i]);
        if (sameLine.isNotEmpty) {
          if (_isExplicitTotalLine(lower) ||
              (!lower.contains('ppn') &&
                  !lower.contains('tax') &&
                  !lower.contains('pajak'))) {
            return (amount: sameLine.last, fromKeyword: true);
          }
          continue;
        }
        // Scan up to 2 lines immediately above for the final paid Rp amount
        for (var back = 1; back <= 2 && i - back >= 0; back++) {
          final prev = lines[i - back];
          final prevLower = prev.toLowerCase();
          if (prevLower.contains('biaya') ||
              prevLower.contains('voucher') ||
              prevLower.contains('subtotal')) {
            break;
          }
          final prevAmounts = extractAmountsFromLine(prev);
          if (prevAmounts.isNotEmpty) {
            return (amount: prevAmounts.last, fromKeyword: true);
          }
        }
      }
    }

    // 2. Priority keyword scan ("Grand Total", "Total Bayar", "Total Incl. PPN", "Paid", ...)
    double? bestKeywordAmount;
    int bestPriority = 999;

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final lower = line.toLowerCase();

      if (_ignoreTotalKeywords.any((ig) => lower.contains(ig)) &&
          !_isExplicitTotalLine(lower)) {
        continue;
      }

      for (var p = 0; p < _totalKeywords.length; p++) {
        if (lower.contains(_totalKeywords[p])) {
          var amounts = extractAmountsFromLine(line);
          if (amounts.isEmpty) {
            // Scan up to 2 non-ignored lines below for column-split thermal receipts
            // (e.g. "Total Incl. PPN" -> "GO-MOBILE (E-WALLET)" -> "Rp 125.000").
            for (var offset = 1; offset <= 2 && i + offset < lines.length; offset++) {
              final nextLine = lines[i + offset];
              final nextLower = nextLine.toLowerCase();
              if (_ignoreTotalKeywords.any(nextLower.contains) &&
                  !_isExplicitTotalLine(nextLower)) {
                break;
              }
              final nextAmounts = extractAmountsFromLine(nextLine);
              if (nextAmounts.isNotEmpty) {
                amounts = nextAmounts;
                break;
              }
            }
          }
          // Fallback for upward-tilted thermal paper where standalone "Rp 125.000"
          // landed 1 row above "Total Incl. PPN".
          if (amounts.isEmpty &&
              i - 1 >= 0 &&
              _isStandaloneCurrencyLine(lines[i - 1])) {
            final prev2HasUnpaidIgnore = i - 2 >= 0 &&
                extractAmountsFromLine(lines[i - 2]).isEmpty &&
                RegExp(
                  r'(subtotal|sub total|diskon|discount|voucher|hemat|ppn|tax|pajak|kembali|tunai)',
                  caseSensitive: false,
                ).hasMatch(lines[i - 2]);
            if (!prev2HasUnpaidIgnore) {
              amounts = extractCurrencyAmountsFromLine(lines[i - 1]);
            }
          }
          if (amounts.isNotEmpty) {
            final candidate = amounts.last;
            if (p < bestPriority ||
                (p == bestPriority && candidate > (bestKeywordAmount ?? 0))) {
              bestPriority = p;
              bestKeywordAmount = candidate;
            }
          }
          break;
        }
      }
    }

    if (bestKeywordAmount != null && bestKeywordAmount > 0) {
      return (amount: bestKeywordAmount, fromKeyword: true);
    }

    // 2.5. Bank / QRIS payment proof hero amount (e.g. myBCA / BCA Mobile:
    //      "Pembayaran QRIS Berhasil" -> "Rp72.000,00" or "m-Transfer BERHASIL" -> "Rp. 150.000,00")
    for (var i = 0; i < lines.length; i++) {
      final lower = lines[i].toLowerCase();
      if (_bankSuccessHeaders.any(lower.contains)) {
        // Check same line and up to 5 lines below (and 1 line above for "-Rp2.012\nBerhasil")
        for (var offset = 0; offset <= 5; offset++) {
          final idx = i + offset;
          if (idx >= lines.length) break;
          final candLower = lines[idx].toLowerCase();
          if (_ignoreTotalKeywords.any(candLower.contains)) continue;
          final rpAmounts = extractCurrencyAmountsFromLine(lines[idx]);
          if (rpAmounts.isNotEmpty) {
            return (amount: rpAmounts.first, fromKeyword: true);
          }
        }
        if (i - 1 >= 0) {
          final prevLower = lines[i - 1].toLowerCase();
          if (!_ignoreTotalKeywords.any(prevLower.contains)) {
            final rpPrev = extractCurrencyAmountsFromLine(lines[i - 1]);
            if (rpPrev.isNotEmpty) {
              return (amount: rpPrev.first, fromKeyword: true);
            }
          }
        }
      }
    }

    // 3. Fallback: sum extracted real line items (which already exclude vouchers/strikethroughs)
    if (items.isNotEmpty) {
      final sum = items.fold<double>(0, (acc, item) => acc + item.price);
      if (sum > 0) return (amount: sum, fromKeyword: false);
    }

    // 4a. Prefer explicit Rp/IDR prefixed amounts on non-ignored lines
    //     (so "Rp72.000,00" always beats any bare unlabeled ID or postal code)
    double maxCurrencyAmount = 0;
    for (final line in lines) {
      final lower = line.toLowerCase();
      if (_ignoreTotalKeywords.any((ig) => lower.contains(ig)) ||
          lower.contains('telp')) {
        continue;
      }
      for (final amt in extractCurrencyAmountsFromLine(line)) {
        if (amt >= 500 && amt <= 500000000 && amt > maxCurrencyAmount) {
          maxCurrencyAmount = amt;
        }
      }
    }
    if (maxCurrencyAmount > 0) {
      return (amount: maxCurrencyAmount, fromKeyword: false);
    }

    // 4b. Last fallback: largest plausible Rupiah amount on non-ignored lines
    double maxAmount = 0;
    for (final line in lines) {
      final lower = line.toLowerCase();
      if (_ignoreTotalKeywords.any((ig) => lower.contains(ig)) ||
          lower.contains('telp')) {
        continue;
      }
      for (final amt in extractAmountsFromLine(line)) {
        if (amt >= 500 && amt <= 50000000 && amt > maxAmount) {
          maxAmount = amt;
        }
      }
    }

    return (amount: maxAmount, fromKeyword: false);
  }

  static bool _hasReadableItemName(String raw) {
    final trimmed = raw.trim();
    if (trimmed.length < 2) return false;
    return RegExp(r'[A-Za-z]{2,}').hasMatch(trimmed);
  }

  static bool _isPureBarcodeOrNumberLine(String line) {
    return RegExp(r'^[\d\s.,\-*/]+$').hasMatch(line.trim());
  }

  /// Detects internal supplier SKU / pack-ratio sub-lines printed beneath product
  /// names on retail receipts (e.g. "AE083AE084 - 12/432", "AC236 - 10/60/240",
  /// "DBo15 12/144", "AB231 20/120e").
  static bool _isSkuOrPackCodeLine(String line) {
    final clean = line.trim();
    if (RegExp(
      r'^[A-Z0-9]{2,16}(?:\s*[-:–]\s*|\s+)\d+(?:\s*/\s*[0-9OoØe]{1,5})+$',
      caseSensitive: false,
    ).hasMatch(clean)) {
      return true;
    }
    if (!clean.contains(' ') &&
        RegExp(
          r'^(?=[A-Z0-9\-/:]*\d{2,})[A-Z]{1,4}\d[A-Z0-9\-/:]*$',
          caseSensitive: false,
        ).hasMatch(clean)) {
      return true;
    }
    return false;
  }

  static bool _isReceiptSeparatorOrAddressHeader(String line) {
    final clean = line.trim();
    final lower = clean.toLowerCase();
    if (clean.isEmpty) return true;
    if (RegExp(r'^[\-=\*\.|_+\s]+$').hasMatch(clean)) return true;
    if (RegExp(r'^-+\s*invoice\s*-+$', caseSensitive: false).hasMatch(clean)) {
      return true;
    }
    if (lower.startsWith('pt.') ||
        lower.startsWith('pt ') ||
        lower.startsWith('(npwp') ||
        lower.startsWith('npwp') ||
        lower.startsWith('gedung ') ||
        lower.startsWith('jalan ') ||
        lower.startsWith('jl.') ||
        lower.startsWith('(fs ') ||
        lower.contains('jakarta selatan') ||
        lower.contains('jakarta pusat') ||
        lower.contains('jakarta barat') ||
        lower.contains('jakarta timur') ||
        lower.contains('jakarta utara')) {
      return true;
    }
    return false;
  }

  static String _cleanRetailProductName(String raw) {
    var clean = raw.trim();
    // Strip internal underscore-prefixed supplier SKU suffixes (e.g. "_CS-169#", "_PPXQ029-2")
    clean = clean.replaceAll(
      RegExp(r'_[A-Z0-9\-]{3,}#?', caseSensitive: false),
      '',
    );
    // Strip trailing hash marker "#"
    clean = clean.replaceAll(RegExp(r'#+$'), '').trim();
    clean = clean.replaceAll(RegExp(r'\s{2,}'), ' ').trim();
    return _toTitleCase(clean.isEmpty ? raw.trim() : clean);
  }

  static String? _findItemNameAbove(
    List<String> lines,
    int priceLineIndex,
    Set<int> consumedLines,
  ) {
    for (var back = 1; back <= 3 && priceLineIndex - back >= 0; back++) {
      final idx = priceLineIndex - back;
      if (consumedLines.contains(idx)) break;

      final cand = lines[idx].trim();
      final candLower = cand.toLowerCase();

      if (_isReceiptSeparatorOrAddressHeader(cand)) break;
      if (_totalKeywords.any(candLower.contains) ||
          _nonItemKeywords.any(candLower.contains)) {
        break;
      }
      if (_isPureBarcodeOrNumberLine(cand)) continue;
      if (_isSkuOrPackCodeLine(cand)) continue;
      if (_hasReadableItemName(cand)) {
        consumedLines.add(idx);
        return _cleanRetailProductName(cand);
      }
    }
    return null;
  }

  static List<ReceiptLineItem> _extractLineItems(List<String> lines) {
    final items = <ReceiptLineItem>[];
    final consumedLines = <int>{};

    final multiLinePriceRegex = RegExp(
      r'^(?:\d{4,14}\s+)?([1-9]\d{0,2}|[Il|])\s*(?:PCS|PC|BTL|PACK|BOX|UNIT|KG|GR)?\s*[xX\*@]\s*(?:Rp\.?\s*)?(\d{1,3}(?:[.,]\d{3})+(?:[.,]\d{2})?|\d{3,7})(?:\s*(?:=|\s)\s*(?:Rp\.?\s*)?(\d{1,3}(?:[.,]\d{3})+(?:[.,]\d{2})?|\d{3,7}))?$',
      caseSensitive: false,
    );

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      final lower = line.toLowerCase();
      if (_totalKeywords.any(lower.contains) ||
          _nonItemKeywords.any(lower.contains)) {
        continue;
      }

      // Pattern 0: Multi-line retail POS price row beneath product name
      //   e.g. MR.D.I.Y.: "3109843  1 X  7.500  7.500" or detached "1 X  18.000  18.000"
      //   e.g. Minimarket: "2 x 15.000 = 30.000" or "2 @15.000  30.000"
      final matchPriceRow = multiLinePriceRegex.firstMatch(line);
      if (matchPriceRow != null) {
        final rawQty = matchPriceRow.group(1)!;
        final qty = RegExp(r'^[Il|]$').hasMatch(rawQty)
            ? 1
            : (int.tryParse(rawQty) ?? 1);
        final unitPrice = parseRupiahToken(matchPriceRow.group(2)!);
        final lineTotal = matchPriceRow.group(3) != null
            ? parseRupiahToken(matchPriceRow.group(3)!)
            : null;
        final resolvedPrice =
            lineTotal ?? (unitPrice != null ? unitPrice * qty : null);

        if (resolvedPrice != null && resolvedPrice >= 500) {
          final itemName = _findItemNameAbove(lines, i, consumedLines);
          consumedLines.add(i);
          if (itemName != null) {
            items.add(
              ReceiptLineItem(
                name: itemName,
                quantity: qty,
                price: resolvedPrice,
              ),
            );
          }
          continue;
        }
      }

      // Pattern 1: "1 x PAKET BAPUT 1   Rp0" or "2x Susu Ultra 38.000"
      final matchQtyPrefix = RegExp(
        r'^(\d{1,2})\s*[xX]\s+(.+?)\s+(?:Rp\.?\s*)?(0|\d{1,3}(?:[.,]\d{3})+(?:[.,]\d{2})?|\d{4,7})$',
      ).firstMatch(line);

      if (matchQtyPrefix != null) {
        final rawName = matchQtyPrefix.group(2)!.trim();
        if (_hasReadableItemName(rawName)) {
          final qty = int.tryParse(matchQtyPrefix.group(1)!) ?? 1;
          final name = _toTitleCase(rawName);
          final rawPrice = matchQtyPrefix.group(3)!;
          final price = rawPrice == '0' ? 0.0 : parseRupiahToken(rawPrice);
          if (price != null && (price == 0 || price >= 500)) {
            consumedLines.add(i);
            items.add(ReceiptLineItem(name: name, quantity: qty, price: price));
            continue;
          }
        }
      }

      // Pattern 2: "Susu Ultra 2x 38.000"
      final matchQtyMid = RegExp(
        r'^(.+?)\s+(\d{1,2})\s*[xX]\s+(?:Rp\.?\s*)?(0|\d{1,3}(?:[.,]\d{3})+(?:[.,]\d{2})?|\d{4,7})$',
      ).firstMatch(line);

      if (matchQtyMid != null) {
        final rawName = matchQtyMid.group(1)!.trim();
        if (_hasReadableItemName(rawName)) {
          final name = _toTitleCase(rawName);
          final qty = int.tryParse(matchQtyMid.group(2)!) ?? 1;
          final rawPrice = matchQtyMid.group(3)!;
          final price = rawPrice == '0' ? 0.0 : parseRupiahToken(rawPrice);
          if (price != null && (price == 0 || price >= 500)) {
            consumedLines.add(i);
            items.add(ReceiptLineItem(name: name, quantity: qty, price: price));
            continue;
          }
        }
      }

      // Pattern 3: "Biaya Pengiriman   Rp5.500" or "Item Name   24.000"
      final matchSimple = RegExp(
        r'^([A-Za-z][A-Za-z0-9\s\-\(\)/\.]{2,36}?)\s{2,}(?:Rp\.?\s*)?(\d{1,3}(?:[.,]\d{3})+(?:[.,]\d{2})?|\d{4,7})$',
      ).firstMatch(line);

      if (matchSimple != null) {
        final rawName = matchSimple.group(1)!.trim();
        if (_hasReadableItemName(rawName) &&
            !_isReceiptSeparatorOrAddressHeader(rawName)) {
          final name = _toTitleCase(rawName);
          final price = parseRupiahToken(matchSimple.group(2)!);
          if (price != null && price >= 500) {
            consumedLines.add(i);
            items.add(ReceiptLineItem(name: name, quantity: 1, price: price));
          }
        }
      }
    }

    return items;
  }

  /// Extracts ONLY amounts explicitly prefixed with Rp / Rp. / IDR
  /// (e.g. "Rp72.000,00", "Rp. 150.000,00", "IDR 250,000.00", "-Rp2.012").
  static List<double> extractCurrencyAmountsFromLine(String line) {
    final results = <double>[];
    final regex = RegExp(
      r'(?:-?\s*(?:Rp\.?|IDR)\s*-?)\s*(\d{1,3}(?:[.,]\d{3})+(?:[.,]\d{2})?|\d{1,9}(?:[.,]\d{2})?)(?!\d)',
      caseSensitive: false,
    );
    for (final match in regex.allMatches(line)) {
      final token = match.group(1);
      if (token == null) continue;
      final parsed = parseRupiahToken(token);
      if (parsed != null && parsed > 0) {
        results.add(parsed);
      }
    }
    return results;
  }

  static List<double> extractAmountsFromLine(String line) {
    final results = <double>[];
    // Ignore lines containing long account/PAN/reference IDs (>= 9 consecutive digits)
    // unless the line also contains an explicit Rp/IDR currency amount.
    if (RegExp(r'\d{9,}').hasMatch(line)) {
      return extractCurrencyAmountsFromLine(line);
    }

    final regex = RegExp(
      r'(?:Rp\.?|IDR)?\s*(?<!\d)(-?\d{1,3}(?:[.,]\d{3})+(?:[.,]\d{2})?|-?\d{4,7})(?!\d)',
      caseSensitive: false,
    );

    for (final match in regex.allMatches(line)) {
      final token = match.group(1);
      if (token == null) continue;
      final fullMatch = match.group(0) ?? '';
      final hasCurrency =
          fullMatch.toLowerCase().contains('rp') ||
              fullMatch.toLowerCase().contains('idr');

      if (!hasCurrency) {
        final unsigned = token.replaceAll('-', '');
        // Skip bare 4-digit years (2020..2035)
        if (RegExp(r'^20[23]\d$').hasMatch(unsigned)) continue;
        // Skip bare leading-zero identifiers (Terminal IDs, ZIP/branch codes)
        if (unsigned.startsWith('0')) continue;
        // Skip bare Indonesian 5-digit postal codes in location lines (e.g. "Bandung, 40257, ID")
        if (RegExp(r'^\d{5}$').hasMatch(unsigned) &&
            RegExp(r',\s*' + unsigned + r'(?:\s*,|\s+ID\b|$)',
                    caseSensitive: false)
                .hasMatch(line)) {
          continue;
        }
      }

      final parsed = parseRupiahToken(token);
      if (parsed != null && parsed > 0) {
        results.add(parsed);
      }
    }
    return results;
  }

  static double? parseRupiahToken(String raw) {
    var token = raw.trim().replaceAll('-', '');
    if (token.isEmpty) return null;

    if (RegExp(r'[.,]\d{2}$').hasMatch(token) && token.length >= 4) {
      token = token.substring(0, token.length - 3);
    }

    final digits = token.replaceAll(RegExp(r'[.,\s]'), '');
    return double.tryParse(digits);
  }

  static String _toTitleCase(String input) {
    final words = input
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .map((w) {
          // Preserve dotted brand acronyms like "MR.D.I.Y." or "D.I.Y."
          if (RegExp(r'^[A-Za-z]{1,3}(?:\.[A-Za-z]{1,2})+\.?$').hasMatch(w)) {
            return w.toUpperCase();
          }
          if (w.length <= 2) return w.toUpperCase();
          return '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}';
        })
        .toList();
    return words.join(' ');
  }
}

/// Satu hasil baca yang sudah dirapikan.
class _Reading {
  _Reading._(this.rows, this.text)
    : lines = [for (final row in rows) row.text],
      lower = text.toLowerCase();

  factory _Reading.from(List<ReceiptRow> rows) => _Reading._([
    for (final row in rows)
      if (ReceiptParser._stripWatermarkNoise(row.text) case final text
          when text.isNotEmpty)
        ReceiptRow(text: ReceiptTextRepair.line(text), height: row.height),
  ], rows.map((row) => row.text).join('\n'));

  final List<ReceiptRow> rows;
  final List<String> lines;

  /// Teks asli, untuk disimpan bersama transaksinya.
  final String text;
  final String lower;
}
