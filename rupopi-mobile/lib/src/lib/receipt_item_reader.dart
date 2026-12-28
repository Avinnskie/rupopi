import '../data/transaction_model.dart';
import 'receipt_total_finder.dart';

/// Membaca daftar barang dari struk kasir. Bentuknya beragam: satu baris
/// berkolom, nama di atas dan harga di bawah, atau jumlah di depan nama.
class ReceiptItemReader {
  ReceiptItemReader._();

  static const _money =
      r'(?:Rp\.?\s*)?(\d{1,3}(?:[.,]\d{3})+(?:[.,]\d{2})?|\d{3,7}(?:[.,]00)?)';
  static const _count = r'(\d{1,4}(?:[.,]\d{1,3})?|[Il|])';
  static const _unit =
      r'(?:PCS|PC|BH|BUAH|BTL|BOTOL|PACK|PAK|PAX|PTG|PORSI|BOX|UNIT|KG|GR|LTR|'
      r'LT|L|LBR|RIM|DUS|KLG|SCH|SACHET|STRIP|STR|TAB|BKS|SLOP|ROLL|SET|EA)';

  /// "1.000 x 10.900 = 10.900", "2 PCS x 5.000", "50 x 250   12.500".
  static final _priceRow = RegExp(
    '^(.*?)(?:(?<=^|\\s)$_count)\\s*$_unit?\\s*[xX*@]\\s*$_money'
    '\\s*[=:]?\\s*(?:$_money)?\\W*\$',
    caseSensitive: false,
  );

  /// "AQUA 600ML   2   3500   7,000" dan "1.000  10.900  10.900".
  static final _columns = RegExp(
    '^(.*?)(?:(?<=^|\\s)$_count)\\s*$_unit?\\s*[xXNKz]?\\s+$_money\\s*[=:]?\\s+$_money\\W*\$',
    caseSensitive: false,
  );

  /// "Cappuccino Hot   1   28,000".
  static final _nameCountTotal = RegExp(
    '^(.*?[A-Za-z].*?)\\s{2,}(\\d{1,3})\\s*[xX]?\\s*$_unit?\\s+$_money\\W*\$',
    caseSensitive: false,
  );

  /// "2x Susu 38.000", "1 Gr Caffe Latte   53,000".
  static final _countFirst = RegExp(
    '^(\\d{1,2})\\s*[xX]?\\s+([A-Za-z].*?)[\\s.]+$_money\\W*\$',
    caseSensitive: false,
  );

  /// "Rendang   25,000   100,000": jumlahnya hilang, tapi bisa dihitung.
  static final _nameUnitTotal = RegExp(
    '^(.*?[A-Za-z].*?)\\s+$_money\\s+$_money\\W*\$',
    caseSensitive: false,
  );

  static final _nameTotal = RegExp(
    '^(.*?[A-Za-z].*?)(?:\\s{2,}|\\.{3,}\\s*|\\s+(?=(?:Rp|\\d{1,3}[.,]\\d{3})))'
    '$_money\\W*\$',
    caseSensitive: false,
  );

  static final _leadingCount = RegExp(r'^\d{1,3}[.,]000\W?[A-Za-z]?\s');

  static final _moneyPair = RegExp(
    '^$_money\\s+$_money\\W*\$',
    caseSensitive: false,
  );

  static final _trailingCount = RegExp(
    '^(.*?[A-Za-z].*?)\\s{2,}(\\d{1,3})\\s*$_unit?\\s*\$',
    caseSensitive: false,
  );

  static final _headerLine = RegExp(
    r'^\W*(?:JL|JLN|JALAN|KOMP|KOMPLEK|RUKO|GEDUNG|LANTAI|RT|RW|KEL|KEC|KAB|KOTA|'
    r'DESA|TELP?|TLP|HP|WA|FAX|NPWP|NO|NOTA|STRUK|BON|KASIR|KSR|TGL|TANGGAL|'
    r'JAM|WAKTU|SHIFT|MEJA|TABLE|ORDER|POS|SERVER|TIKET|MASUK|KELUAR|LAMA|'
    r'PULAU|VOLUME|OPERATOR|OPERATOR ID|CHK|CHECK|BILL|INVOICE|FAKTUR|MEMBER|'
    r'PELANGGAN|CUSTOMER|STATUS|WIFI|EMAIL|WWW|PT|GOL|GERBANG|KODE POS|SPBU|MOBIL|MOTOR|HARGA)\b',
    caseSensitive: false,
  );

  static final _footerLine = RegExp(
    r'\b(?:TERIMA\s*KASIH|THANK|BARANG YANG|LAYANAN KONSUMEN|CUSTOMER CARE|'
    r'KRITIK|SMS|CALL)\b',
    caseSensitive: false,
  );

  static final _isDigitalFee = RegExp(
    r'\b(?:BIAYA|ONGKIR)\b',
    caseSensitive: false,
  );

  /// Baris harga per satuan di struk SPBU, bukan barang tersendiri.
  static final _rateLine = RegExp(
    r'^\W*(?:HARGA|PRICE)\s*/|/\s*(?:LITER|LITRE|KG)\b',
    caseSensitive: false,
  );

  static List<ReceiptLineItem> read(List<String> lines) {
    final kinds = [for (final line in lines) ReceiptTotalFinder.kindOf(line)];
    final items = <ReceiptLineItem>[];
    final used = <int>{};

    for (var i = 0; i < lines.length; i++) {
      if (kinds[i] != ReceiptLineKind.other) {
        // Daftar barang selesai begitu totalnya muncul. Sebelum ada barang,
        // kata seperti itu biasanya hanya judul kolom.
        final closes =
            kinds[i] == ReceiptLineKind.total ||
            kinds[i] == ReceiptLineKind.subtotal ||
            kinds[i] == ReceiptLineKind.change;
        if (closes &&
            items.isNotEmpty &&
            ReceiptTotalFinder.amountsIn(lines[i]).isNotEmpty) {
          break;
        }
        continue;
      }
      final line = lines[i].trim();
      if (_headerLine.hasMatch(line) ||
          _footerLine.hasMatch(line) ||
          _rateLine.hasMatch(line) ||
          _isDigitalFee.hasMatch(line)) {
        continue;
      }
      final item = _itemAt(lines, kinds, i, used);
      if (item != null) items.add(item);
    }
    return items;
  }

  static ReceiptLineItem? _itemAt(
    List<String> lines,
    List<ReceiptLineKind> kinds,
    int index,
    Set<int> used,
  ) {
    final line = lines[index].trim();

    for (final pattern in [_priceRow, _columns]) {
      final match = pattern.firstMatch(line);
      if (match == null) continue;
      final count = _parseCount(match[2]!);
      final unit = ReceiptTotalFinder.parse(match[3]!);
      final printed = match[4] == null
          ? null
          : ReceiptTotalFinder.parse(match[4]!);
      if (count == null || count <= 0 || unit == null) continue;
      final computed = count * unit;
      final agrees = printed != null && (printed - computed).abs() <= 1.5;
      if (identical(pattern, _columns) && !agrees) continue;
      final price = printed ?? computed;
      if (price < 100) continue;

      final own = _cleanName(match[1]!);
      final name = _isName(own) ? own : _nameAbove(lines, kinds, index, used);
      if (name == null) continue;
      used.add(index);
      return ReceiptLineItem(
        name: name,
        // "1000x" adalah "1.000 x" yang titiknya hilang, jadi jumlahnya
        // dihitung ulang dari harganya.
        quantity: agrees || printed == null || count < 100
            ? _wholeCount(count)
            : _wholeCount(printed / unit),
        price: price.roundToDouble(),
      );
    }

    // "PARACETAMOL 500   2 STRIP" lalu "4.500   9.000" di bawahnya.
    if (_moneyPair.firstMatch(line) case final match? when index > 0) {
      final unit = ReceiptTotalFinder.parse(match[1]!);
      final price = ReceiptTotalFinder.parse(match[2]!);
      final above = lines[index - 1].trim();
      final split = _trailingCount.firstMatch(above);
      final count = split == null ? 1 : int.parse(split[2]!);
      if (unit != null &&
          price != null &&
          (unit * count - price).abs() <= 1.5 &&
          !used.contains(index - 1) &&
          kinds[index - 1] == ReceiptLineKind.other) {
        final name = _cleanName(split?[1] ?? above);
        if (_isName(name)) {
          used.addAll([index - 1, index]);
          return ReceiptLineItem(name: name, quantity: count, price: price);
        }
      }
    }

    if (_countFirst.firstMatch(line) case final match?) {
      final price = ReceiptTotalFinder.parse(match[3]!);
      final name = _cleanName(match[2]!);
      if (price != null && price >= 100 && _isName(name)) {
        used.add(index);
        return ReceiptLineItem(
          name: name,
          quantity: int.parse(match[1]!),
          price: price,
        );
      }
    }
    if (_nameCountTotal.firstMatch(line) case final match?) {
      final price = ReceiptTotalFinder.parse(match[3]!);
      final name = _cleanName(match[1]!);
      final count = int.parse(match[2]!);
      if (price != null && price >= 100 && count > 0 && _isName(name)) {
        used.add(index);
        return ReceiptLineItem(name: name, quantity: count, price: price);
      }
    }
    if (_nameUnitTotal.firstMatch(line) case final match?) {
      final unit = ReceiptTotalFinder.parse(match[2]!);
      final price = ReceiptTotalFinder.parse(match[3]!);
      final name = _cleanName(match[1]!);
      if (unit != null &&
          price != null &&
          unit >= 100 &&
          price % unit == 0 &&
          price ~/ unit <= 99 &&
          _isName(name)) {
        used.add(index);
        return ReceiptLineItem(
          name: name,
          quantity: price ~/ unit,
          price: price,
        );
      }
    }
    if (_nameTotal.firstMatch(line) case final match?) {
      final token = match[2]!;
      final price = ReceiptTotalFinder.parse(token);
      final name = _cleanName(match[1]!);
      final looksLikeMoney =
          token.contains(RegExp(r'[.,]')) ||
          line.contains(RegExp(r'Rp', caseSensitive: false));
      if (price != null &&
          _isName(name) &&
          (looksLikeMoney ? price >= 100 : price >= 500 && price < 100000) &&
          !RegExp(r'\d{1,2}[/-]\d{1,2}[/-]\d{2,4}').hasMatch(line)) {
        used.add(index);
        return ReceiptLineItem(name: name, quantity: 1, price: price);
      }
    }
    // Baris yang isinya angka saja, tepat di bawah nama yang belum berharga.
    // Jumlah dan tanda kalinya boleh rusak asal harganya masih terbaca.
    if (index > 0 &&
        line.contains(RegExp(r'\d[.,]\d{3}')) &&
        !line.contains(RegExp(r'[A-Za-z]{3}|\d[/\-]\d{1,2}[/\-]\d'))) {
      final amounts = ReceiptTotalFinder.amountsIn(line);
      if (amounts.length > 1 && _leadingCount.hasMatch(line)) {
        amounts.removeAt(0);
      }
      if (amounts.isNotEmpty) {
        final name = _nameAbove(lines, kinds, index, used, reach: 1);
        if (name != null) {
          used.add(index);
          return ReceiptLineItem(name: name, quantity: 1, price: amounts.last);
        }
      }
    }
    return null;
  }

  static double? _parseCount(String raw) {
    if (RegExp(r'^[Il|]$').hasMatch(raw)) return 1;
    // "1.000 x" adalah satu barang dengan tiga angka desimal, bukan seribu.
    return double.tryParse(raw.replaceAll(',', '.'));
  }

  static int _wholeCount(double count) {
    final whole = count.round();
    return (count - whole).abs() < 0.001 && whole > 0 ? whole : 1;
  }

  static String? _nameAbove(
    List<String> lines,
    List<ReceiptLineKind> kinds,
    int index,
    Set<int> used, {
    int reach = 3,
  }) {
    for (var i = index - 1; i >= 0 && i >= index - reach; i--) {
      if (used.contains(i)) return null;
      final line = lines[i].trim();
      if (RegExp(r'^[\-=_*.\s]+$').hasMatch(line)) return null;
      if (_isPackCode(line) || !line.contains(RegExp('[A-Za-z]{2}'))) continue;
      if (kinds[i] != ReceiptLineKind.other || _headerLine.hasMatch(line)) {
        return null;
      }
      final name = _cleanName(line);
      if (!_isName(name)) continue;
      used.add(i);
      return name;
    }
    return null;
  }

  /// Kode pemasok di bawah nama barang, misalnya "AE083AE084 - 12/432".
  static bool _isPackCode(String line) =>
      RegExp(
        r'^[A-Z0-9]{2,16}(?:\s*[-:]\s*|\s+)\d+(?:\s*/\s*[0-9OoØe]{1,5})+$',
        caseSensitive: false,
      ).hasMatch(line) ||
      RegExp(
        r'^(?=\S*\d{2,})[A-Z]{1,4}\d[A-Z0-9\-/:]*$',
        caseSensitive: false,
      ).hasMatch(line);

  static bool _isName(String name) =>
      RegExp(r'[A-Za-z]').allMatches(name).length >= 3;

  static String _cleanName(String raw) {
    var name = raw.trim();
    // Kode barang di depan nama: "0038457 - OISHI" atau "DO3845- OISHI".
    name = name.replaceFirstMapped(
      RegExp(r'^([0-9A-Z]{4,14})(?:\s*-\s*|\s{2,}|\s+)(?=[A-Za-z0-9])'),
      (m) => RegExp(r'\d').allMatches(m[1]!).length >= 4 ? '' : m[0]!,
    );
    name = name
        .replaceAll(RegExp(r'_[A-Z0-9\-]{3,}#?', caseSensitive: false), '')
        .replaceAll(RegExp(r'^[\s\-:.,*]+|[\s\-:.,#=(]+$'), '')
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .trim();
    return titleCase(name);
  }

  static String titleCase(String input) => input
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .map((w) {
        // Singkatan bertitik seperti "MR.D.I.Y." dibiarkan huruf besar.
        if (RegExp(r'^[A-Za-z]{1,3}(?:\.[A-Za-z]{1,2})+\.?$').hasMatch(w)) {
          return w.toUpperCase();
        }
        if (w.length <= 2) return w.toUpperCase();
        return '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}';
      })
      .join(' ');
}
