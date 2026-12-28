import 'voice_words.dart';

/// Satu nominal yang terdengar. [from] dan [to] menunjuk urutan katanya.
class SpokenAmount {
  const SpokenAmount({
    required this.value,
    required this.from,
    required this.to,
    this.isGuess = false,
    this.hasScale = false,
  });

  final double value;
  final int from;
  final int to;

  /// Diucapkan tanpa "ribu", misalnya "bensin lima puluh".
  final bool isGuess;

  /// Kata "ribu" atau "juta" ikut terdengar.
  final bool hasScale;
}

class _Chunk {
  const _Chunk(
    this.value,
    this.end, {
    this.scale = 1,
    this.isExact = false,
    this.isSlang = false,
  });

  final double value;
  final int end;

  /// 1.000 untuk "ribu", 1.000.000 untuk "juta", 1 kalau tidak disebut.
  final double scale;

  /// Tertulis utuh seperti "25.000" sehingga tidak perlu ditebak satuannya.
  final bool isExact;
  final bool isSlang;
}

/// Membaca angka cara orang Indonesia mengucapkannya: "dua lima ribu",
/// "sejuta dua ratus", "lima belas ribu lima ratus", "goceng", "7 koma 5 juta",
/// juga bentuk tulisan pengenal suara seperti "Rp25.000" dan "20 5000".
class SpokenNumberReader {
  const SpokenNumberReader(this.words);

  final List<VoiceWord> words;

  static const Map<String, int> _units = {
    'satu': 1, 'atu': 1, 'dua': 2, 'duwa': 2, 'tiga': 3, 'tigo': 3, //
    'empat': 4, 'ampat': 4, 'lima': 5, 'limo': 5, 'enam': 6, 'anam': 6, //
    'tujuh': 7, 'tuju': 7, 'delapan': 8, 'lapan': 8, 'dlapan': 8, //
    'sembilan': 9, 'semilan': 9, 'sembilang': 9,
  };

  static const Map<String, double> _scales = {
    'ribu': 1e3, 'rb': 1e3, 'k': 1e3, 'ribuan': 1e3, 'rban': 1e3, //
    'rebu': 1e3, 'juta': 1e6, 'jt': 1e6, 'jutaan': 1e6, 'jeti': 1e6, //
    'miliar': 1e9, 'milyar': 1e9,
  };

  static const Map<String, double> _slang = {
    'gopek': 500, 'seceng': 1000, 'noceng': 2000, 'samceng': 3000, //
    'goceng': 5000, 'gotun': 5000, 'ceban': 10000, 'noban': 20000, //
    'jigo': 25000, 'samban': 30000, 'gocap': 50000, 'goban': 50000, //
    'cepek': 100000, 'nopek': 200000, 'cetiau': 1e6, 'setiau': 1e6,
  };

  /// "Gocheng" dan "ce ban" ditulis macam-macam oleh pengenal suara.
  static final Map<String, double> _slangBySound = {
    for (final MapEntry(:key, :value) in _slang.entries)
      VoiceWords.sound(key): value,
  };

  static double? _slangOf(String word) =>
      _slang[word] ??
      (word.length < 5 ? null : _slangBySound[VoiceWords.sound(word)]);

  static const _halves = {
    'setengah': 0.5, 'separuh': 0.5, 'seperempat': 0.25, //
    '½': 0.5, '1/2': 0.5, '¼': 0.25, '1/4': 0.25, '¾': 0.75, '3/4': 0.75,
  };

  static const _currency = {'rp', 'rupiah', 'perak', 'idr', 'rp.'};

  /// Satuan barang atau waktu: angka sebelum kata ini bukan uang.
  static const counters = {
    'gelas', 'porsi', 'botol', 'bungkus', 'kotak', 'buah', 'biji', 'pcs', //
    'pc', 'kilo', 'kg', 'gram', 'gr', 'g', 'ons', 'liter', 'l', 'ml', //
    'meter',
    'm',
    'cm',
    'km',
    'kilometer',
    'orang',
    'org',
    'lembar',
    'pasang', //
    'ekor', 'ikat', 'sachet', 'saset', 'pak', 'pack', 'dus', 'kardus', //
    'karung', 'slice', 'potong', 'tusuk', 'mangkok', 'mangkuk', 'piring', //
    'cup', 'gb', 'mb', 'giga', 'bulan', 'minggu', 'hari', 'tahun', 'jam', //
    'menit', 'kali', 'x', 'persen', '%', 'tiket', 'kamar', 'malam', 'set', //
    'roll', 'galon', 'tabung', 'strip', 'tablet', 'butir', 'lusin', 'rim', //
    'halaman', 'putaran', 'watt', 'batang', 'loyang', 'slop', 'kaleng', //
    'kantong', 'karton', 'renteng', 'pax', 'item', 'macam', 'anak',
  };

  /// Angka sesudah kata ini adalah urutan, waktu, atau nama.
  static const _labels = {
    'jam', 'pukul', 'tanggal', 'tgl', 'nomor', 'nomer', 'no', 'level', //
    'lantai', 'blok', 'gate', 'kelas', 'semester', 'km', 'episode', 'eps', //
    'seri', 'tipe', 'type', 'ukuran', 'size', 'umur', 'usia', 'meja', //
    'kamar', 'rt', 'rw', 'jilid', 'versi', 'gang', 'jalan', 'ke', 'bulan', //
    'tahun', 'minggu', 'hari', 'angkatan', 'part', 'studio',
  };

  /// Kata yang wajar datang tepat sesudah nominal.
  static const _closers = {
    'pakai', 'pake', 'pakek', 'lewat', 'via', 'dari', 'dengan', 'tunai', //
    'cash', 'di', 'buat', 'untuk', 'sama', 'dan', 'terus', 'trus', 'lalu', //
    'ya', 'yah', 'aja', 'saja', 'doang', 'tadi', 'kemarin', 'semalam', //
    'barusan', 'masuk', 'ke', 'plus', 'gopay', 'dana', 'ovo', 'bca', //
    'qris', 'shopeepay', 'lah', 'deh', 'bayar', 'dibayar', 'kembali', 'jadi',
  };

  /// Pembelian yang lazim di bawah sepuluh ribu, jadi "parkir dua" wajar
  /// dibaca dua ribu sedangkan "kopi dua" berarti dua gelas.
  static const _smallSpends = {
    'parkir', 'toilet', 'pengamen', 'harga', 'harganya', 'seharga', //
    'bayar', 'cuma', 'ongkos', 'permen', 'kerupuk', 'gorengan',
  };

  String _at(int i) => i >= 0 && i < words.length ? words[i].key : '';

  bool isCounted(int i) => counters.contains(_at(i));

  List<SpokenAmount> read({Set<int> skip = const {}}) {
    final exact = <SpokenAmount>[];
    final guesses = <SpokenAmount>[];
    var i = 0;
    while (i < words.length) {
      if (skip.contains(i)) {
        i++;
        continue;
      }
      final found = _amountAt(i, skip);
      if (found == null) {
        i++;
        continue;
      }
      final (amount, end) = found;
      if (amount != null) (amount.isGuess ? guesses : exact).add(amount);
      i = end > i ? end : i + 1;
    }
    return exact.isNotEmpty ? exact : guesses.take(1).toList();
  }

  /// Bilangan bulat kecil mulai kata [i], untuk jumlah barang dan tanggal.
  (int value, int end)? smallNumberAt(int i) {
    final group = _group(i);
    if (group == null || group.isExact || group.value > 999) return null;
    if (group.value != group.value.roundToDouble() || group.value < 1) {
      return null;
    }
    return (group.value.round(), group.end);
  }

  (SpokenAmount?, int)? _amountAt(int i, Set<int> skip) {
    var at = i;
    var hasCurrency = false;
    if (_at(at) == 'rp' || _at(at) == 'rp.' || _at(at) == 'idr') {
      hasCurrency = true;
      at++;
    }
    final first = _chunk(at);
    if (first == null) return null;

    var value = first.value;
    var end = first.end;
    var isExact = first.isExact || first.scale > 1 || first.isSlang;
    var scale = first.scale;
    if (first.isSlang) {
      // "noban goceng" = 25.000
      for (var next = _chunk(end); next != null && next.isSlang;) {
        if (next.value >= value) break;
        value += next.value;
        end = next.end;
        next = _chunk(end);
      }
    } else {
      while (scale > 1 && !skip.contains(end)) {
        final tail = _tail(end, scale);
        if (tail == null) break;
        value += tail.value;
        end = tail.end;
        scale = tail.scale;
      }
    }

    if (_currency.contains(_at(end))) {
      hasCurrency = true;
      end++;
    } else if (_at(end) == 'an') {
      end++;
    }

    value = value.roundToDouble();
    if (value <= 0) return (null, end);
    if (isExact) {
      return (
        value < 100
            ? null
            : SpokenAmount(
                value: value,
                from: i,
                to: end,
                hasScale: first.scale > 1 || first.isSlang,
              ),
        end,
      );
    }
    if (hasCurrency) {
      final isShort = value < 100;
      return (
        SpokenAmount(
          value: isShort ? value * 1000 : value,
          from: i,
          to: end,
          isGuess: isShort,
        ),
        end,
      );
    }

    final previous = _at(i - 1);
    if (_labels.contains(previous) || isCounted(end) && !skip.contains(end)) {
      return (null, end);
    }
    if (value >= 1000) {
      final isYear = value >= 1990 && value <= 2099 && _isMonth(previous);
      final isAmount = !isYear && value <= 99999999 && value % 50 == 0;
      return (
        isAmount ? SpokenAmount(value: value, from: i, to: end) : null,
        end,
      );
    }
    final closes =
        end >= words.length ||
        skip.contains(end) ||
        words[end - 1].endsClause ||
        _closers.contains(_at(end));
    final isPlausible = value >= 10 || _smallSpends.contains(previous);
    if (!closes || !isPlausible) {
      return (null, end);
    }
    return (
      SpokenAmount(value: value * 1000, from: i, to: end, isGuess: true),
      end,
    );
  }

  static const _months = {
    'januari', 'februari', 'maret', 'april', 'mei', 'juni', 'juli', //
    'agustus', 'september', 'oktober', 'november', 'desember', 'tahun',
  };

  bool _isMonth(String word) => _months.contains(word);

  /// Lanjutan sesudah "juta" atau "ribu".
  _Chunk? _tail(int at, double scale) {
    final next = _chunk(at);
    if (next == null || next.isSlang || next.value <= 0) return null;
    if (next.scale > 1) return next.scale < scale ? next : null;
    if (isCounted(next.end) || _currency.contains(_at(at))) return null;
    if (next.isExact || next.value >= 1000) {
      return next.value < scale ? _Chunk(next.value, next.end) : null;
    }
    if (next.value != next.value.roundToDouble()) return null;
    if (scale >= 1e6) {
      // "sejuta dua" = 1,2 juta; "sejuta dua ratus" = 1,2 juta.
      final value = next.value < 10
          ? next.value * scale / 10
          : next.value * scale / 1000;
      return _Chunk(value, next.end);
    }
    // "lima belas ribu lima ratus"
    return next.value >= 100 ? _Chunk(next.value, next.end) : null;
  }

  /// Satu bagian angka beserta satuannya.
  _Chunk? _chunk(int at) {
    final word = _at(at);
    if (word.isEmpty) return null;

    final slang = _slangOf(word);
    if (slang != null) {
      final next = _at(at + 1);
      if (next == 'ribu' || next == 'rb' || next == 'ceng') {
        // "cepek ceng" = 100.000, "gopek ribu" = 500.000
        final base = slang >= 10000 ? slang : slang * 1000;
        return _Chunk(base, at + 2, scale: 1e3);
      }
      return _Chunk(slang, at + 1, isSlang: true);
    }

    final whole = switch (word) {
      'seribu' || 'serebu' || 'saribu' || 'sewu' => 1e3,
      'sejuta' || 'sajuta' => 1e6,
      'semiliar' || 'semilyar' => 1e9,
      _ => null,
    };
    if (whole != null) return _withHalf(whole, at + 1, whole);

    final half = _halves[word];
    if (half != null) {
      final scale = _scales[_at(at + 1)];
      return scale == null ? null : _Chunk(half * scale, at + 2, scale: scale);
    }

    final group = _group(at);
    if (group == null) return null;
    var value = group.value;
    var end = group.end;

    // "tujuh koma lima juta"
    if ((_at(end) == 'koma' || _at(end) == 'titik') && value < 1000) {
      final decimals = smallNumberAt(end + 1);
      if (decimals != null && _scales.containsKey(_at(decimals.$2))) {
        value += decimals.$1 / (decimals.$1 >= 10 ? 100 : 10);
        end = decimals.$2;
      }
    }
    // "dua setengah juta", "tiga perempat juta"
    if (_halves.containsKey(_at(end)) && _scales.containsKey(_at(end + 1))) {
      value += _halves[_at(end)]!;
      end++;
    } else if (_at(end) == 'perempat' && _scales.containsKey(_at(end + 1))) {
      value /= 4;
      end++;
    }

    final scale = _scales[_at(end)];
    if (scale == null) {
      return _Chunk(value, end, isExact: group.isExact);
    }
    // "1.250 ribu" sudah berisi ribuan, "25.000 ribu" jelas salah dengar.
    if (group.isExact && value >= 10000) {
      return _Chunk(value, end + 1, scale: scale, isExact: true);
    }
    return _withHalf(value * scale, end + 1, scale);
  }

  /// "dua juta setengah" dan "sejuta setengah".
  _Chunk _withHalf(double value, int end, double scale) {
    if (_halves[_at(end)] == 0.5 && !_scales.containsKey(_at(end + 1))) {
      final next = _at(end + 1);
      if (!counters.contains(next)) {
        return _Chunk(value + scale / 2, end + 1, scale: scale);
      }
    }
    return _Chunk(value, end, scale: scale);
  }

  static const _multipliers = {'puluh', 'belas', 'ratus', 'pulu', 'blas'};

  /// Bilangan di bawah seribu dari kata atau angka, atau satu angka utuh.
  _Chunk? _group(int at) {
    final digits = _digits(
      _at(at),
      beforeScale: _scales.containsKey(_at(at + 1)),
    );
    if (digits != null) {
      final (value, isExact) = digits;
      final next = _at(at + 1);
      if (!isExact && value < 10 && _multipliers.contains(next)) {
        return _wordGroup(at);
      }
      if (!isExact && value == value.roundToDouble()) {
        final joined = _joinDigits(value, at + 1);
        if (joined != null) return joined;
      }
      return _Chunk(value, at + 1, isExact: isExact);
    }
    return _wordGroup(at);
  }

  /// "20 5000", "250 3500", dan "100 25 ribu": satu bilangan yang ditulis
  /// terpisah.
  _Chunk? _joinDigits(double value, int next) {
    if (value < 20 || value > 990 || value % 10 != 0) return null;
    final isHundreds = value % 100 == 0;
    final limit = isHundreds ? 100 : 10;
    final other = _digits(
      _at(next),
      beforeScale: _scales.containsKey(_at(next + 1)),
    );
    if (other == null || other.$1 != other.$1.roundToDouble()) return null;
    if (other.$1 >= 1000 && other.$1 % 100 == 0) {
      final thousands = other.$1 / 1000;
      return thousands < limit
          ? _Chunk((value + thousands) * 1000, next + 1, isExact: true)
          : null;
    }
    if (other.$1 < 1 || other.$1 >= limit) return null;
    if (isHundreds) {
      final rest = _joinDigits(other.$1, next + 1);
      if (rest != null && !rest.isExact) {
        return _Chunk(value + rest.value, rest.end);
      }
    }
    return isCounted(next + 1) ? null : _Chunk(value + other.$1, next + 1);
  }

  int? _unit(int at) {
    final word = _units[_at(at)];
    if (word != null) return word;
    final digit = int.tryParse(_at(at));
    return digit != null && digit > 0 && digit < 10 ? digit : null;
  }

  bool _multiplies(int at) => _multipliers.contains(_at(at));

  _Chunk? _wordGroup(int at) {
    var value = 0.0;
    var end = at;

    if (_at(end) == 'seratus' || _at(end) == 'saratus') {
      value = 100;
      end++;
    } else {
      final unit = _unit(end);
      if (unit != null && _at(end + 1) == 'ratus') {
        value = unit * 100;
        end += 2;
      }
    }
    final hasHundreds = end > at;

    final word = _at(end);
    if (word == 'sepuluh' || word == 'sepulu') {
      return _Chunk(value + 10, end + 1);
    }
    if (word == 'sebelas' || word == 'seblas') {
      return _Chunk(value + 11, end + 1);
    }
    if (word == 'selawe') return _Chunk(value + 25, end + 1);
    if (word == 'seket') return _Chunk(value + 50, end + 1);

    final unit = _unit(end);
    if (unit == null) {
      if (hasHundreds) {
        // "seratus 25 ribu"
        final digits = _digits(word, beforeScale: false);
        if (digits != null && !digits.$2 && digits.$1 < 100) {
          return _Chunk(value + digits.$1, end + 1);
        }
        return _Chunk(value, end);
      }
      return null;
    }

    final next = _at(end + 1);
    if (next == 'belas' || next == 'blas') {
      return _Chunk(value + 10 + unit, end + 2);
    }
    if (next == 'puluh' || next == 'pulu') {
      value += unit * 10;
      end += 2;
      final last = _unit(end);
      // "dua puluh lima belas ribu" adalah 20 lalu 15 ribu.
      if (last != null && !_multiplies(end + 1)) {
        return _Chunk(value + last, end + 1);
      }
      return _Chunk(value, end);
    }
    if (next == 'ratus') {
      // "seratus dua ratus": bilangan berikutnya, bukan lanjutan.
      return hasHundreds ? _Chunk(value, end) : null;
    }

    final isWord = _units.containsKey(word);
    final second = isWord ? _units[next] : null;
    if (second != null && !_multiplies(end + 2) && (unit > 1 || hasHundreds)) {
      final third = hasHundreds ? null : _units[_at(end + 2)];
      if (third != null && !_multiplies(end + 3)) {
        // "dua tujuh lima" = 275
        return _Chunk(unit * 100.0 + second * 10 + third, end + 3);
      }
      // "dua lima" = 25, "seratus dua lima" = 125
      return _Chunk(value + unit * 10 + second, end + 2);
    }
    // Yang tersisa: "seratus lima" atau jumlah barang di depan nominal.
    if (hasHundreds && isWord && _digits(next, beforeScale: false) != null) {
      return _Chunk(value, end);
    }
    return _Chunk(value + unit, end + 1);
  }

  static final _number = RegExp(r'^\d+(?:[.,]\d+)*$');

  /// Angka tertulis. Nilai kedua benar kalau ribuannya sudah lengkap.
  (double, bool)? _digits(String token, {required bool beforeScale}) {
    var text = token;
    if (!_number.hasMatch(text)) return null;
    if (!beforeScale) text = text.replaceFirst(RegExp(r'[.,]00$'), '');
    if (RegExp(r'^\d{1,3}(?:\.\d{3})+(?:,\d{1,2})?$').hasMatch(text)) {
      final whole = text.split(',').first.replaceAll('.', '');
      return (double.parse(whole), true);
    }
    if (RegExp(r'^\d{1,3}(?:,\d{3})+$').hasMatch(text)) {
      return (double.parse(text.replaceAll(',', '')), true);
    }
    if (RegExp(r'^\d+$').hasMatch(text)) {
      return text.length > 12 ? null : (double.parse(text), false);
    }
    if (beforeScale && RegExp(r'^\d+[.,]\d{1,2}$').hasMatch(text)) {
      return (double.parse(text.replaceAll(',', '.')), false);
    }
    return null;
  }
}
