import 'dart:math' as math;

/// Perbaikan salah baca yang lazim di struk: angka yang terbaca huruf, titik
/// ribuan yang berubah, dan label seperti "T0TAL" atau "KEMBALl".
class ReceiptTextRepair {
  ReceiptTextRepair._();

  static const _digitFor = {
    'O': '0', 'o': '0', 'Ø': '0', 'Q': '0', 'D': '0', //
    'I': '1', 'l': '1', '|': '1', '!': '1', //
    'Z': '2', 'z': '2', 'S': '5', 's': '5', 'B': '8',
  };

  /// Huruf dan angka yang bentuknya mirip di cetakan termal yang pudar.
  static const _lookalikes = [
    'O0QDCGU', 'I1LTJ|!', 'S5', 'B8ER', 'Z27', 'A4', //
    'MNHW', 'KRXH', 'PFR', 'VYU', 'CG6', 'EF', 'TY7',
  ];

  static const _digitish = r'[0-9OoØQDIl|!SsBZz]';

  static final _wideCharacters = {
    '（': '(', '）': ')', '：': ':', '，': ',', '．': '.', '＝': '=', //
    '×': 'x', '–': '-', '—': '-', '−': '-',
  };

  static final _spacedWord = RegExp(
    r'(?<![A-Za-z])(?:[A-Z]\s){3,}[A-Z](?![A-Za-z])',
  );

  static final _amountWithLetters = RegExp(
    '(?<![A-Za-z0-9.,])$_digitish{1,3}(?:[.,]$_digitish{3})+'
    r'(?:[.,][0-9OoQD]{2})?(?![A-Za-z0-9])',
  );

  static final _looseSeparator = RegExp(
    r'(?<=^|\s{2}|[=:]\s?|[Rr][Pp]\.?\s?)(\d{1,3})\s?([.,])\s?(\d{3})'
    r'(?=\s*$|\s{2}|\s*[=,])',
  );

  static final _colonSeparator = RegExp(
    r'(?<![\d:])(\d{1,3}):(\d{3})(?![\d:])',
  );

  /// Merapikan satu baris tanpa mengubah kata-katanya.
  static String line(String raw) {
    var text = raw;
    _wideCharacters.forEach((from, to) => text = text.replaceAll(from, to));
    text = text.replaceAllMapped(
      _spacedWord,
      (m) => m[0]!.replaceAll(RegExp(r'\s'), ''),
    );
    text = text.replaceAllMapped(_amountWithLetters, (m) {
      final token = m[0]!;
      final digits = RegExp(r'\d').allMatches(token).length;
      if (digits < 2) return token;
      return token.split('').map((c) => _digitFor[c] ?? c).join();
    });
    text = text.replaceAllMapped(_colonSeparator, (m) => '${m[1]}.${m[2]}');
    text = text.replaceAllMapped(
      _looseSeparator,
      (m) => '${m[1]}${m[2]}${m[3]}',
    );
    return text.trim();
  }

  /// Kata label struk beserta batas salah bacanya. Kata pendek dibuat ketat
  /// supaya nama barang seperti "TUNA" tidak dianggap "TUNAI".
  static const Map<String, double> _labelWords = {
    'TOTAL': 1, 'SUBTOTAL': 1.4, 'GRAND': 0.8, 'JUMLAH': 1, //
    'BELANJA': 1.2, 'PEMBAYARAN': 1.6, 'BAYAR': 0.8, 'DIBAYAR': 1, //
    'TAGIHAN': 1.2, 'TUNAI': 0.8, 'CASH': 0.8, 'KEMBALI': 1.2, //
    'KEMBALIAN': 1.6, 'CHANGE': 1, 'DISKON': 0.9, 'DISCOUNT': 1.4, //
    'POTONGAN': 1.4, 'VOUCHER': 1.2, 'PAJAK': 0.8, 'SERVICE': 1, //
    'PEMBULATAN': 1.6, 'ROUNDING': 1.4, 'DEBIT': 0.8, 'KREDIT': 0.9, //
    'TRANSFER': 1.4, 'SALDO': 0.8,
  };

  /// Kata sungguhan yang hanya berbeda satu huruf dari label.
  static const _realWords = {
    'CHARGE', 'BELANDA', 'ORANGE', 'BAYAM', 'BAYI', 'TUNA', 'CASHEW', 'CASE', //
    'TOTE', 'GRANDE', 'RANGE', 'CASHIER',
  };

  static const Map<String, String> _shortLabels = {
    'TTL': 'TOTAL', 'TOT': 'TOTAL', 'TTAL': 'TOTAL', 'TOTL': 'TOTAL', //
    'JML': 'JUMLAH', 'JMLH': 'JUMLAH', 'JLH': 'JUMLAH', 'JUM': 'JUMLAH', //
    'BYR': 'BAYAR', 'KBL': 'KEMBALI', 'KMBL': 'KEMBALI', 'KMB': 'KEMBALI', //
    'KEMB': 'KEMBALI', 'CHG': 'CHANGE', 'BLJ': 'BELANJA', //
    'DISC': 'DISKON', 'DISK': 'DISKON', 'DSC': 'DISKON', 'POT': 'POTONGAN', //
    'TNI': 'TUNAI', 'GT': 'GRAND TOTAL', 'STL': 'SUBTOTAL',
  };

  static final _brokenTotal = RegExp(
    r'\b[TIL1Y]?[TIL1][L1I]\s*(?=BELANJA|BAYAR|HARGA|PEMBAYARAN)',
  );

  /// Versi huruf besar dari baris, dengan label yang sudah dibetulkan. Hanya
  /// untuk mengenali baris, bukan untuk ditampilkan.
  static String label(String line) {
    final words = line
        .toUpperCase()
        // "BAYARRP 100.000"
        .replaceAllMapped(RegExp(r'([A-Z]{3,})RP\b'), (m) => '${m[1]} RP')
        .replaceAllMapped(
          RegExp(r'[A-Z0-9Ø|!]+'),
          (m) => _repairLabelWord(m[0]!),
        );
    return words
        .replaceAllMapped(_brokenTotal, (_) => 'TOTAL ')
        .replaceAllMapped(
          // "TOTALBELANJA" dan "HARGAJUAL" yang spasinya hilang.
          RegExp(
            r'\b(TOTAL|JUMLAH|GRAND|HARGA|SUB|UANG|NON)'
            r'(?=BELANJA|BAYAR|HARGA|TOTAL|JUAL|KEMBALI|TUNAI)',
          ),
          (m) => '${m[1]} ',
        );
  }

  static String _repairLabelWord(String word) {
    final short = _shortLabels[word];
    if (short != null) return short;
    final letters = RegExp(r'[A-Z]').allMatches(word).length;
    if (word.length < 4 ||
        letters < 2 ||
        _labelWords.containsKey(word) ||
        _realWords.contains(word)) {
      return word;
    }
    String? best;
    var bestDistance = double.infinity;
    _labelWords.forEach((target, limit) {
      if ((target.length - word.length).abs() > limit) return;
      final d = distance(word, target);
      if (d <= limit && d < bestDistance) {
        best = target;
        bestDistance = d;
      }
    });
    return best ?? word;
  }

  static bool _isLookalike(String a, String b) =>
      _lookalikes.any((group) => group.contains(a) && group.contains(b));

  /// Jarak sunting yang memaklumi karakter mirip: "MAKT" ke "MART" hanya 0,4.
  static double distance(String a, String b) {
    if (a == b) return 0;
    var previous = List<double>.generate(b.length + 1, (i) => i.toDouble());
    for (var i = 0; i < a.length; i++) {
      final current = List<double>.filled(b.length + 1, i + 1.0);
      for (var j = 0; j < b.length; j++) {
        final swap = a[i] == b[j]
            ? 0.0
            : _isLookalike(a[i], b[j])
            ? 0.4
            : 1.0;
        current[j + 1] = math.min(
          math.min(current[j] + 1, previous[j + 1] + 1),
          previous[j] + swap,
        );
      }
      previous = current;
    }
    return previous.last;
  }

  static final _notNameCharacter = RegExp(r'[^A-Z0-9]');

  /// Kemiripan dua nama toko, 0 sampai 1, tanpa memedulikan spasi dan tanda.
  static double similarity(String a, String b) {
    final left = a.toUpperCase().replaceAll(_notNameCharacter, '');
    final right = b.toUpperCase().replaceAll(_notNameCharacter, '');
    final longest = math.max(left.length, right.length);
    if (longest == 0) return 0;
    return 1 - distance(left, right) / longest;
  }

  static const _shopWords = [
    'MART', 'TOKO', 'MINIMARKET', 'SUPERMARKET', 'SWALAYAN', 'APOTEK', //
    'WARUNG', 'RESTO', 'RESTORAN', 'RESTAURANT', 'CAFE', 'KAFE', 'COFFEE', //
    'BAKERY', 'BAKSO', 'STORE', 'MARKET', 'LAUNDRY', 'KANTIN', 'DEPOT', //
    'KEDAI', 'KIOS', 'MARTABAK', 'BENGKEL', 'MOTOR', 'SALON', 'BARBERSHOP', //
    'PHARMACY', 'KLINIK', 'GROSIR', 'FROZEN', 'PLASTIK', 'BANGUNAN', //
    'PARKING', 'FARMA', 'EXPRESS',
  ];

  static final _shopPattern = RegExp(
    r'\b(?:'
    '${_shopWords.join('|')}'
    r'|KOPI|RM|TB|FC|SPBU|SHOP|MIE|ROTI|WARTEG|AYAM|FOOD|DIGITAL)\b',
  );

  static bool mentionsShop(String line) =>
      _shopPattern.hasMatch(line.toUpperCase());

  /// Membetulkan kata usaha di nama toko: "CB Makt" menjadi "CB Mart".
  static String shopName(String name) =>
      name.replaceAllMapped(RegExp(r'[A-Za-z0-9]{4,}'), (m) {
        final word = m[0]!;
        final upper = word.toUpperCase();
        if (_shopWords.contains(upper)) return word;
        for (final target in _shopWords) {
          if (target.length != upper.length) continue;
          final limit = target.length <= 5 ? 0.4 : 0.8;
          if (distance(upper, target) <= limit) return target;
        }
        return word;
      });
}
