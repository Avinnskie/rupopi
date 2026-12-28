import 'dart:math' as math;

import 'receipt_item_reader.dart';
import 'receipt_layout.dart';
import 'receipt_text_repair.dart';
import 'receipt_total_finder.dart';

/// Toko yang pernah kamu catat. Dipakai untuk membetulkan nama yang salah
/// terbaca dan menebak kategorinya.
typedef KnownMerchant = ({String name, String categoryId});

/// Nama toko hasil baca. [certainty] dipakai untuk memilih di antara beberapa
/// hasil baca dari foto yang sama.
typedef ReceiptMerchant = ({String name, String? categoryId, double certainty});

/// Membaca nama toko dan tanggal dari struk kasir.
class ReceiptHeaderReader {
  ReceiptHeaderReader._();

  static const _headerRows = 9;

  static const _brands = [
    'INDOMARET', 'ALFAMART', 'ALFAMIDI', 'ALFA EXPRESS', 'LAWSON', //
    'FAMILYMART', 'CIRCLE K', 'SUPERINDO', 'SUPER INDO', 'HYPERMART', //
    'TRANSMART', 'CARREFOUR', 'LOTTE MART', 'LOTTEMART', 'GIANT', 'HERO', //
    'RANCH MARKET', 'FARMERS MARKET', 'FOODMART', 'YOGYA', 'BORMA', //
    'KOPI KENANGAN', 'FORE COFFEE', 'STARBUCKS', 'JANJI JIWA', 'TOMORO', //
    'POINT COFFEE', 'EXCELSO', 'MIXUE', 'CHATIME', 'HOKBEN', 'SOLARIA', //
    'MCDONALD', 'BURGER KING', 'PIZZA HUT', 'RICHEESE', 'WINGSTOP', //
    'YOSHINOYA', 'JCO', 'J.CO', 'DUNKIN', 'BREADTALK', 'HOLLAND BAKERY', //
    'ES TELER 77', 'D COST', 'GACOAN', 'PERTAMINA', 'SHELL', 'VIVO', //
    'KIMIA FARMA', 'APOTEK K24', 'APOTEK K-24', 'CENTURY', 'GUARDIAN', //
    'WATSONS', 'GRAMEDIA', 'UNIQLO', 'IKEA', 'ACE HARDWARE', 'AZKO', //
    'MR.D.I.Y.', 'MR.DIY', 'MR DIY', 'MINISO', 'KKV', 'MATAHARI', //
    'RAMAYANA', 'ERAFONE', 'KFC', 'SPBU', 'CGV', 'XXI',
  ];

  /// Nama badan usaha yang tercetak di struk waralaba.
  static const _companies = {
    'INDOMARCO PRISMATAMA': 'Indomaret',
    'SUMBER ALFARIA TRIJAYA': 'Alfamart',
    'MIDI UTAMA INDONESIA': 'Alfamidi',
    'LION SUPER INDO': 'Superindo',
    'MATAHARI PUTRA PRIMA': 'Hypermart',
    'FAST FOOD INDONESIA': 'KFC',
    'SARI COFFEE INDONESIA': 'Starbucks',
    'DAYA INDAH YASA': 'MR.D.I.Y.',
    'REKSO NASIONAL FOOD': "McDonald's",
    'SARI MELATI KENCANA': 'Pizza Hut',
    'BUMI BERKAH BOGA': 'Kopi Kenangan',
  };

  static final _notAName = RegExp(
    r'^\W*(?:JL|JLN|JALAN|KOMP|KOMPLEK|RUKO|BLOK|LOT|GEDUNG|LANTAI|RT|RW|KEL|'
    r'KEC|KAB|KOTA|DESA|TELP?|TLP|TELEPON|HP|WA|FAX|NPWP|GST|NO|NOTA|BON|KASIR|'
    r'KSR|TGL|TANGGAL|DATE|TIME|JAM|WAKTU|SHIFT|MEJA|TABLE|ORDER|SERVER|TIKET|'
    r'CHK|WWW|HTTP|EMAIL|SELAMAT|WELCOME|TERIMA|KRITIK|LAYANAN|OPERATOR|'
    r'FAKTUR|INVOICE|RECEIPT|TAX|SIMPLIFIED|STRUK|CASH|MASUK|KELUAR|PELANGGAN|'
    r'CUSTOMER|MEMBER|COMPANY|COPY|REPRINT|QTY|ITEM|HARGA|SITE|CO)\b',
    caseSensitive: false,
  );

  static final _legalPrefix = RegExp(
    r'^\W*(?:PT|P\.T)\b\.?',
    caseSensitive: false,
  );

  static ReceiptMerchant? merchant(
    List<ReceiptRow> rows, {
    List<KnownMerchant> known = const [],
  }) {
    final header = <ReceiptRow>[];
    for (final row in rows) {
      if (header.length >= _headerRows) break;
      final text = row.text.trim();
      if (ReceiptTotalFinder.kindOf(text) == ReceiptLineKind.total &&
          ReceiptTotalFinder.amountsIn(text).isNotEmpty) {
        break;
      }
      // Begitu ada harga, kepala struknya sudah lewat.
      if (header.isNotEmpty && RegExp(r'\d[.,]\d{3}(?![.\d])').hasMatch(text)) {
        break;
      }
      header.add(row);
    }

    ReceiptMerchant? brand;
    for (final row in header) {
      final name = _brandIn(row.text);
      if (name != null) {
        brand = (name: name, categoryId: null, certainty: 9);
        break;
      }
    }

    final candidates = <({String text, double score})>[];
    final heights = [for (final r in rows) r.height]..sort();
    final usual = heights.isEmpty ? 0.0 : heights[heights.length ~/ 2];
    for (final row in header) {
      final text = _tidy(row.text);
      if (!_canBeName(text)) continue;
      final isShop = ReceiptTextRepair.mentionsShop(
        ReceiptTextRepair.shopName(text),
      );
      final size = usual <= 0
          ? 0.0
          : ((row.height / usual - 1) * 2).clamp(0.0, 1.6).toDouble();
      candidates.add((
        text: text,
        score:
            4 -
            0.7 * candidates.length +
            size +
            (isShop ? 1.6 : 0) -
            (_legalPrefix.hasMatch(text) ? 1.2 : 0),
      ));
    }

    // Toko langganan didahulukan: namanya sudah pernah kamu betulkan sendiri.
    // Urutan [known] sudah menaruh yang paling sering dikunjungi di depan.
    for (final shop in known) {
      final length = shop.name.replaceAll(RegExp('[^A-Za-z0-9]'), '').length;
      if (length < 4) continue;
      final needed = length >= 8 ? 0.8 : 0.84;
      for (final candidate in candidates.take(5)) {
        final likeness = ReceiptTextRepair.similarity(
          ReceiptTextRepair.shopName(candidate.text),
          shop.name,
        );
        if (likeness < needed) continue;
        return (
          name: shop.name,
          categoryId: shop.categoryId,
          certainty: 10 + likeness,
        );
      }
    }
    if (brand != null) return brand;

    if (candidates.isNotEmpty) {
      final best = candidates.reduce((a, b) => b.score > a.score ? b : a);
      return (
        name: ReceiptItemReader.titleCase(
          ReceiptTextRepair.shopName(best.text),
        ),
        categoryId: null,
        certainty: best.score,
      );
    }
    // Kepala struknya terpotong, tapi mereknya disebut di bagian lain.
    for (final row in rows) {
      final name = _brandIn(row.text, exactOnly: true);
      if (name != null) return (name: name, categoryId: null, certainty: 2);
    }
    return null;
  }

  static String? _brandIn(String line, {bool exactOnly = false}) {
    final text = _tidy(line);
    final upper = text.toUpperCase();
    for (final entry in _companies.entries) {
      if (upper.contains(entry.key)) return entry.value;
    }
    for (final brand in _brands) {
      final exact = RegExp(
        '(?<![A-Z])${RegExp.escape(brand)}(?![A-Z])',
      ).hasMatch(upper);
      if (exact) return ReceiptItemReader.titleCase(_withoutNoise(text));
      if (exactOnly || brand.length < 6) continue;
      // Salah baca satu dua huruf: "IND0MARET", "ALFAMARI".
      final words = upper.split(RegExp(r'\s+'));
      final span = brand.split(' ').length;
      for (var i = 0; i + span <= words.length; i++) {
        final piece = words.sublist(i, i + span).join(' ');
        if (piece.length == brand.length &&
            ReceiptTextRepair.distance(piece, brand) <=
                (brand.length >= 8 ? 1.2 : 0.8)) {
          return ReceiptItemReader.titleCase(
            _withoutNoise(
              [...words.take(i), brand, ...words.skip(i + span)].join(' '),
            ),
          );
        }
      }
    }
    return null;
  }

  static String _tidy(String raw) => raw
      .replaceAll(RegExp(r'[=*_~#<>|\[\]{}"“”‘`^]+'), ' ')
      .replaceAll(RegExp(r'\s{2,}'), ' ')
      .replaceAll(RegExp(r"^[\s\-:.,']+|[\s\-:,'/]+$"), '')
      .trim();

  static String _withoutNoise(String text) => text
      .replaceAll(RegExp(r'[^a-zA-Z0-9\s\-&.]'), '')
      .replaceAll(RegExp(r'\s{2,}'), ' ')
      .trim();

  static bool _canBeName(String text) {
    final letters = RegExp('[A-Za-z]').allMatches(text).length;
    final digits = RegExp(r'\d').allMatches(text).length;
    if (letters < 3 || digits > letters) return false;
    if (text.length > 42) return false;
    if (_notAName.hasMatch(text)) return false;
    // Alamat dan nomor telepon tanpa awalan "Jl" atau "Telp".
    if (RegExp(
      r'\b(?:JL|JLN|JALAN|TELP|TLP)\b',
      caseSensitive: false,
    ).hasMatch(text)) {
      return false;
    }
    return !RegExp(r'\d{1,2}[/\-.]\d{1,2}[/\-.]\d{2}|\d{5,}').hasMatch(text);
  }

  static const _months = {
    'JAN': 1, 'FEB': 2, 'PEB': 2, 'MAR': 3, 'APR': 4, 'MEI': 5, 'MAY': 5, //
    'JUN': 6, 'JUL': 7, 'AGU': 8, 'AGS': 8, 'AGT': 8, 'AUG': 8, 'SEP': 9, //
    'OKT': 10, 'OCT': 10, 'NOV': 11, 'NOP': 11, 'DES': 12, 'DEC': 12,
  };

  static const _monthNames =
      r'(JAN|FEB|PEB|MAR|APR|MEI|MAY|JUN|JUL|AGU|AGS|AGT|AUG|SEP|OKT|OCT|NOV|'
      r'NOP|DES|DEC)[A-Z]*';

  /// Tahunnya boleh menempel ke jam: "17/12/202610:02".
  static final _numericDate = RegExp(
    r'(\d{1,2})\s?[/\-.]\s?(\d{1,2})\s?[/\-.]\s?'
    r'(20\d{2}|\d{2})(?:(?!\d|[.,]\d)|(?=\d{1,2}[:.]\d{2}))',
  );
  static final _isoDate = RegExp(
    r'(?<!\d)(20\d{2})\s?[/\-.]\s?(\d{1,2})\s?[/\-.]\s?(\d{1,2})(?!\d)',
  );
  static final _dayMonthName = RegExp(
    "(?<!\\d)(\\d{1,2})[\\s\\-/.]*$_monthNames[\\s\\-/.,']*(20\\d{2}|\\d{2})(?:(?!\\d)|(?=\\d{1,2}[:.]\\d{2}))",
  );
  static final _monthNameDay = RegExp(
    "(?<![A-Z])$_monthNames[\\s\\-/.]*(\\d{1,2})[\\s\\-/.,']*(20\\d{2}|\\d{2})(?!\\d)",
  );
  static final _time = RegExp(
    r'(?<![\d.,])([01]?\d|2[0-3])[:.]\s?([0-5]\d)(?:[:.][0-5]\d)?(?!\d|[.,]\d)\s*(AM|PM)?',
  );

  /// Tanggal belanja yang paling masuk akal. Struk jarang bertanggal masa
  /// depan atau lebih tua dari dua tahun, jadi angka seperti itu diabaikan.
  static DateTime? date(List<String> lines, DateTime now) {
    ({DateTime day, int line, double score})? best;
    void consider(int year, int month, int day, int line, double bonus) {
      final fullYear = year < 100 ? 2000 + year : year;
      if (month < 1 || month > 12 || day < 1 || day > 31) return;
      final date = DateTime(fullYear, month, day);
      if (date.month != month) return;
      final age = now.difference(date).inDays;
      if (age < -1 || age > 730) return;
      final label = lines[line].toUpperCase();
      final score =
          bonus +
          (RegExp(r'\b(?:TGL|TANGGAL|DATE|WAKTU)\b').hasMatch(label) ? 2 : 0) +
          (_time.hasMatch(label) ? 0.5 : 0) -
          math.min(age.abs(), 365) / 365 -
          (RegExp(
                r'\b(?:EXP|BERLAKU|S\.D|KEMBALI SEBELUM|AMBIL)\b',
              ).hasMatch(label)
              ? 3
              : 0);
      if (best == null || score > best!.score) {
        best = (day: date, line: line, score: score);
      }
    }

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i].toUpperCase();
      for (final m in _isoDate.allMatches(line)) {
        consider(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!), i, 1);
      }
      for (final m in _numericDate.allMatches(line)) {
        consider(int.parse(m[3]!), int.parse(m[2]!), int.parse(m[1]!), i, 1);
      }
      for (final m in _dayMonthName.allMatches(line)) {
        consider(int.parse(m[3]!), _months[m[2]!]!, int.parse(m[1]!), i, 1.5);
      }
      for (final m in _monthNameDay.allMatches(line)) {
        consider(int.parse(m[3]!), _months[m[1]!]!, int.parse(m[2]!), i, 1.2);
      }
    }
    final found = best;
    if (found == null) return null;

    // Jamnya biasanya di baris yang sama atau tepat di sebelahnya.
    for (final offset in [0, 1, -1]) {
      final index = found.line + offset;
      if (index < 0 || index >= lines.length) continue;
      final text = lines[index]
          .toUpperCase()
          .replaceAll(_isoDate, ' ')
          .replaceAll(_numericDate, ' ');
      for (final m in _time.allMatches(text)) {
        // Titik sebagai pemisah jam hanya dipercaya di sebelah tanggalnya.
        if (offset != 0 && !m[0]!.contains(':')) continue;
        var hour = int.parse(m[1]!);
        if (m[3] == 'PM' && hour < 12) hour += 12;
        if (m[3] == 'AM' && hour == 12) hour = 0;
        return found.day.add(Duration(hours: hour, minutes: int.parse(m[2]!)));
      }
    }
    return found.day.add(Duration(hours: now.hour, minutes: now.minute));
  }
}
