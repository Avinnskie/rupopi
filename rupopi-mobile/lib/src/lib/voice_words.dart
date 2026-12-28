import 'dart:math' as math;

/// Satu kata dari kalimat yang diucapkan, beserta letaknya di teks.
class VoiceWord {
  const VoiceWord(this.text, this.start, this.end, {this.endsClause = false});

  /// Tulisan aslinya, dipakai untuk judul transaksi.
  final String text;
  final int start;
  final int end;

  /// Ada koma atau titik tepat sesudah kata ini.
  final bool endsClause;

  String get key => text.toLowerCase();
}

/// Merapikan hasil pengenal suara sebelum dipahami: ejaan yang salah dengar,
/// singkatan yang dieja per huruf, dan nama merek yang terpotong spasi.
class VoiceWords {
  VoiceWords._();

  static RegExp _whole(String pattern) => RegExp(
    '(?<![\\p{L}\\p{N}])(?:$pattern)(?![\\p{L}\\p{N}])',
    caseSensitive: false,
    unicode: true,
  );

  static const _before =
      r'(?<=\b(?:pakai|pake|pakek|lewat|via|scan|dengan|bayar|dibayar|dari|ke|masuk|di)\s)';

  /// "pakepca" dan "daripca": kata depan yang menempel ke nama dompet.
  static const _names =
      'gopay|gopai|gopi|dana|ovo|shopeepay|linkaja|[bp]ca|bri|bni|bsi|'
      'mandiri|jago|jenius|seabank|tunai|cash|qris|rekening';

  /// Urutannya penting: yang panjang lebih dulu.
  static final List<(RegExp, String)> _misheard = [
    (
      RegExp(
        '(?<=\\b(?:lewat|masuk|dari|pakai|pake|via))(?=(?:$_names)\\b)',
        caseSensitive: false,
      ),
      ' ',
    ),
    (
      RegExp(
        '(?<=\\bke)(?=(?:gopay|gopai|dana|ovo|[bp]ca|rekening)\\b)',
        caseSensitive: false,
      ),
      ' ',
    ),
    (RegExp('$_before(?:[bp]?ca|pce|bce)\\b', caseSensitive: false), 'BCA'),
    (_whole(r'(?:es|s|e|eh)[\s-]+s?alah'), 'eh salah'),
    (_whole(r'mas[iu][hn]g?[\s-]+mas[iu][hn]g?'), 'masing masing'),
    // Dompet dan bank
    (
      _whole(r'sh?op(?:e|ee|i|ie|y)\s?-?pa?[iy]e?|es\s?pay|s\s?pay'),
      'ShopeePay',
    ),
    (
      _whole(
        r'go\s?-?\s?pa[iy]|gop[eèéiy]|gopey|gu\s?pa[iy]|gok\s?pay|gope[iy]',
      ),
      'GoPay',
    ),
    (_whole(r'(?:link|ling|lingk)\s?-?aja'), 'LinkAja'),
    (_whole(r'[ei]\s?-?\s?walle?t|dompet (?:digital|elektronik)'), 'e-wallet'),
    (_whole(r'b\s?\.?\s?c\s?\.?\s?a|b[ei]\s?c[ei]\s?a'), 'BCA'),
    (_whole(r'b\s\.?\s?r\s\.?\s?i|be\s?er\s?i'), 'BRI'),
    (_whole(r'b\s\.?\s?n\s\.?\s?i|be\s?en\s?i'), 'BNI'),
    (_whole(r'b\s\.?\s?s\s\.?\s?i|be\s?es\s?i'), 'BSI'),
    (_whole(r'o\s?-?vo'), 'OVO'),
    (
      _whole(r'[qk]\s?ris|q\s?r\s?i\s?s|k[iy]u?\s?ris|kuris|qr(?: code)?'),
      'QRIS',
    ),
    (_whole(r'i\s?\.?\s?saku'), 'i.saku'),
    (_whole(r'debet|kartu debit'), 'debit'),
    (_whole(r'm\s?-?\s?bank(?:ing)?|mobile banking|em banking'), 'm-banking'),
    (
      RegExp('$_before(?:kes|kesh|cas|kash|kas)\\b', caseSensitive: false),
      'cash',
    ),
    (_whole(r'tun[ae][iye]|tunaih'), 'tunai'),
    // Toko, makanan, dan layanan
    (_whole(r'indo\s?mar\w{1,3}'), 'Indomaret'),
    (_whole(r'al[fpv]a\s?mar(?:t|et)'), 'Alfamart'),
    (_whole(r'al[fpv]a\s?mi?di'), 'Alfamidi'),
    (_whole(r'go\s?-?\s?food|go\s?-?\s?fud'), 'GoFood'),
    (_whole(r'grab\s?-?\s?(?:food|fud)'), 'GrabFood'),
    (_whole(r'sh?op(?:e|ee|i|ie)\s?-?\s?(?:food|fud)'), 'ShopeeFood'),
    (_whole(r'go\s?-?\s?ride|go\s?-?\s?raid'), 'GoRide'),
    (_whole(r'go\s?-?\s?car'), 'GoCar'),
    (_whole(r'go\s?-?\s?jek'), 'Gojek'),
    (_whole(r'me[kc]\s?-?\s?di|m\s?c\s?d|mcdonald\W?s?|mc donald\W?s?'), 'McD'),
    (_whole(r'k\s?f\s?c|ka\s?ef\s?ce|kaefsi'), 'KFC'),
    (_whole(r'mi[xk]\s?-?\s?(?:ue|u|sue|su|we)|mi\s?xue'), 'Mixue'),
    (_whole(r'ga\s?coan|gacowan'), 'Gacoan'),
    (_whole(r'star\s?ba[ck]k?s?|starbuck'), 'Starbucks'),
    (_whole(r'toko\s?pedia|tokped'), 'Tokopedia'),
    (_whole(r'sh?op(?:ee|i|ie)'), 'Shopee'),
    (_whole(r'net\s?flik?[sx]|netflik'), 'Netflix'),
    (_whole(r'spoti\s?f(?:y|ai|i)'), 'Spotify'),
    (_whole(r'indi\s?hom[e]?'), 'IndiHome'),
    (_whole(r'mobile?\s?l[ae]ge?n\w{0,3}|em\s?el'), 'Mobile Legends'),
    (_whole(r'k\s?-?\s?(?:24|dua empat)|ka dua (?:puluh )?empat'), 'K24'),
    (_whole(r'warteh|war teg'), 'warteg'),
    (_whole(r'pertalit|perta lite?|pertalait'), 'pertalite'),
    (_whole(r'perta\s?mak?[xs]'), 'pertamax'),
    (_whole(r'bengsin|bensi'), 'bensin'),
    (_whole(r'top\s?-?\s?ap|to\s?pup|top\s?-?\s?up|topap'), 'top up'),
  ];

  static final _numberThenThousand = RegExp(
    r'(?<=(?:\d|puluh|belas|ratus|satu|dua|tiga|empat|lima|enam|tujuh|delapan|sembilan|sepuluh|sebelas|seratus|setengah)\s?)'
    r'(?:rebu\w?|ribu[hkst]|libu|riboo|ripu|rubu|ribo|reboot?|rb)\b',
    caseSensitive: false,
  );

  static final _politeness = _whole(
    r'terima ?kasih(?: banyak)?|makasih|halo|hai|hey|tolong|rupopi|apa namanya|kalau nggak salah|kalo gak salah',
  );

  static String repair(String raw) {
    var text = raw
        .replaceAll(RegExp(r'[“”"]'), ' ')
        .replaceAll('’', "'")
        .replaceAll('–', '-')
        .replaceAll('\u00a0', ' ');
    for (final (pattern, fixed) in _misheard) {
      text = text.replaceAll(pattern, fixed);
    }
    return text
        .replaceAll(_politeness, ' ')
        .replaceAll(_numberThenThousand, ' ribu')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static final _wordPattern = RegExp(
    r"[\p{L}\p{N}½¼¾%@&'.,/+-]+",
    unicode: true,
  );
  static final _digitsThenLetters = RegExp(r'^(\d[\d.,]*)([a-z%]+)$');
  static final _fusedCurrency = RegExp(r'^(rp\.?|idr)(\d.*)$');

  static const _fusedUnits = {
    'rb', 'ribu', 'ribuan', 'rban', 'k', 'jt', 'juta', 'jutaan', 'm', //
    'miliar', 'milyar', 'perak', 'x', 'kg', 'gb', 'mb', 'l', 'ml', 'gr', //
    'g', 'pcs', 'orang', 'km', 'liter', '%', 'an', 'ratus', 'puluh', 'belas',
  };

  static List<VoiceWord> split(String text) {
    final words = <VoiceWord>[];
    void add(String t, int start, {bool endsClause = false}) => words.add(
      VoiceWord(t, start, start + t.length, endsClause: endsClause),
    );

    for (final m in _wordPattern.allMatches(text)) {
      var raw = m[0]!;
      var start = m.start;
      while (raw.isNotEmpty && ".,-/+'&".contains(raw[0])) {
        raw = raw.substring(1);
        start++;
      }
      final trimmed = raw.replaceFirst(RegExp(r"[.,\-/+'&]+$"), '');
      final endsClause = RegExp(
        r'[.,]',
      ).hasMatch(raw.substring(trimmed.length));
      if (trimmed.isEmpty) continue;
      final lower = trimmed.toLowerCase();

      if (trimmed.length > 1 && trimmed.startsWith('@')) {
        add('@', start);
        add(trimmed.substring(1), start + 1, endsClause: endsClause);
        continue;
      }

      final currency = _fusedCurrency.firstMatch(lower);
      final offset = currency == null ? 0 : currency[1]!.length;
      if (currency != null) add(trimmed.substring(0, offset), start);
      final body = trimmed.substring(offset);

      final fused = _digitsThenLetters.firstMatch(body.toLowerCase());
      if (fused != null && _fusedUnits.contains(fused[2])) {
        final digits = fused[1]!.replaceFirst(RegExp(r'[.,]+$'), '');
        add(body.substring(0, digits.length), start + offset);
        add(
          body.substring(fused[1]!.length),
          start + offset + fused[1]!.length,
          endsClause: endsClause,
        );
        continue;
      }

      final parts = body.split('-');
      if (parts.length > 1 &&
          parts.every((p) => p.length > 1) &&
          !lower.startsWith('e-') &&
          !lower.startsWith('m-')) {
        var at = start + offset;
        for (var i = 0; i < parts.length; i++) {
          add(parts[i], at, endsClause: endsClause && i == parts.length - 1);
          at += parts[i].length + 1;
        }
        continue;
      }
      add(body, start + offset, endsClause: endsClause);
    }
    return words;
  }

  static final Map<String, String> _sounds = {};

  /// Ejaan menurut bunyinya, supaya "Kenanga", "kenanggan", dan "Kenangan"
  /// berdekatan.
  static String sound(String text) {
    // Dipanggil untuk setiap kata kunci setiap kali ada kata baru terdengar.
    if (_sounds.length > 3000) _sounds.clear();
    return _sounds[text] ??= _soundOf(text);
  }

  static String _soundOf(String text) {
    var s = text.toLowerCase().replaceAll(
      RegExp(r'[^\p{L}\p{N}]', unicode: true),
      '',
    );
    const swaps = [
      ('sh', 's'), ('sy', 's'), ('ph', 'f'), ('ch', 'c'), ('ck', 'k'), //
      ('qu', 'k'), ('q', 'k'), ('x', 'ks'), ('v', 'f'), ('oo', 'u'), //
      ('ee', 'i'), ('ai', 'e'), ('ay', 'e'), ('ey', 'e'), ('ei', 'e'), //
      ('y', 'i'), ('z', 's'), ('ca', 'ka'), ('co', 'ko'), ('cu', 'ku'),
    ];
    for (final (from, to) in swaps) {
      s = s.replaceAll(from, to);
    }
    s = s.replaceAllMapped(RegExp(r'(.)\1+'), (m) => m[1]!);
    return s.length > 3 && s.endsWith('h') ? s.substring(0, s.length - 1) : s;
  }

  /// Kemiripan bunyi, 0 sampai 1.
  static double alike(String a, String b) {
    final x = sound(a);
    final y = sound(b);
    if (x.isEmpty || y.isEmpty) return 0;
    if (x == y) return 1;
    final longest = math.max(x.length, y.length);
    if ((x.length - y.length).abs() > longest * 0.3) return 0;
    var previous = List<int>.generate(y.length + 1, (i) => i);
    for (var i = 1; i <= x.length; i++) {
      final row = List<int>.filled(y.length + 1, i);
      for (var j = 1; j <= y.length; j++) {
        row[j] = math.min(
          math.min(row[j - 1] + 1, previous[j] + 1),
          previous[j - 1] + (x[i - 1] == y[j - 1] ? 0 : 1),
        );
      }
      previous = row;
    }
    return 1 - previous[y.length] / longest;
  }
}
