import '../data/category_catalog.dart';
import '../data/transaction_model.dart';
import '../data/wallet_model.dart';
import 'voice_date_reader.dart';
import 'voice_lexicon.dart';
import 'voice_number_reader.dart';
import 'voice_wallet_finder.dart';
import 'voice_words.dart';

/// Transaksi yang pernah dicatat. Dipakai untuk mengenali nama yang salah
/// dengar dan mengikuti kategori yang biasa kamu pilih.
typedef SpokenHabit = ({String title, String categoryId, bool isIncome});

/// Satu transaksi yang dipahami dari kalimat yang diucapkan.
class ParsedVoiceTransaction {
  const ParsedVoiceTransaction({
    required this.rawTranscript,
    required this.type,
    required this.amount,
    required this.title,
    required this.categoryId,
    this.sourceWalletId,
    this.destinationWalletId,
    required this.confidence,
    this.isTopUp = false,
    this.detectedBrandHint,
    this.occurredAt,
    this.discountAmount = 0,
    this.otherAmounts = const [],
    this.isAmountGuess = false,
    this.hasOwnTitle = false,
    this.hasOwnWallet = false,
    this.hasOwnType = false,
    this.missingWallet,
  });

  final String rawTranscript;
  final TransactionType type;
  final double amount;
  final String title;
  final String categoryId;
  final String? sourceWalletId;
  final String? destinationWalletId;
  final double confidence;
  final bool isTopUp;
  final String? detectedBrandHint;

  /// Kosong berarti baru saja.
  final DateTime? occurredAt;

  /// Hemat dari voucher atau diskon yang ikut disebut.
  final double discountAmount;

  /// Bacaan nominal lain yang juga masuk akal, untuk dipilih sendiri.
  final List<double> otherAmounts;

  /// "Bensin lima puluh" dibaca 50.000 karena "ribu" tidak disebut.
  final bool isAmountGuess;

  /// Bagian yang benar-benar diucapkan, bukan isian bawaan.
  final bool hasOwnTitle;
  final bool hasOwnWallet;
  final bool hasOwnType;

  /// Dompet yang disebut tetapi belum ada di aplikasi.
  final String? missingWallet;

  bool get hasAmount => amount > 0;

  ParsedVoiceTransaction copyWith({
    String? rawTranscript,
    TransactionType? type,
    double? amount,
    String? title,
    String? categoryId,
    String? sourceWalletId,
    String? destinationWalletId,
    DateTime? occurredAt,
    double? discountAmount,
    List<double>? otherAmounts,
    bool? isAmountGuess,
    bool? hasOwnWallet,
    String? missingWallet,
    bool forgetMissingWallet = false,
  }) => ParsedVoiceTransaction(
    rawTranscript: rawTranscript ?? this.rawTranscript,
    type: type ?? this.type,
    amount: amount ?? this.amount,
    title: title ?? this.title,
    categoryId: categoryId ?? this.categoryId,
    sourceWalletId: sourceWalletId ?? this.sourceWalletId,
    destinationWalletId: destinationWalletId ?? this.destinationWalletId,
    confidence: confidence,
    isTopUp: isTopUp,
    detectedBrandHint: detectedBrandHint,
    occurredAt: occurredAt ?? this.occurredAt,
    discountAmount: discountAmount ?? this.discountAmount,
    otherAmounts: otherAmounts ?? this.otherAmounts,
    isAmountGuess: isAmountGuess ?? this.isAmountGuess,
    hasOwnTitle: hasOwnTitle,
    hasOwnWallet: hasOwnWallet ?? this.hasOwnWallet,
    hasOwnType: hasOwnType,
    missingWallet: forgetMissingWallet
        ? null
        : missingWallet ?? this.missingWallet,
  );
}

/// Semua yang dipahami dari satu ucapan. Bisa berisi beberapa transaksi.
class VoiceReading {
  const VoiceReading({required this.transcript, required this.items});

  final String transcript;

  /// Paling sedikit satu, walau belum ada nominalnya.
  final List<ParsedVoiceTransaction> items;

  ParsedVoiceTransaction get first => items.first;
  bool get hasAmount => items.any((i) => i.hasAmount);
  double get total => items.fold(0, (sum, i) => sum + i.amount);
}

/// Bisa diganti parser lain (misalnya berbasis cloud) tanpa mengubah halaman.
abstract class VoiceExpenseParser {
  Future<ParsedVoiceTransaction> parse(
    String transcript, {
    required List<WalletModel> wallets,
    String? defaultWalletId,
  });
}

/// Memahami ucapan bahasa Indonesia sehari-hari, langsung di ponsel.
class LocalIndonesianVoiceParser implements VoiceExpenseParser {
  const LocalIndonesianVoiceParser();

  @override
  Future<ParsedVoiceTransaction> parse(
    String transcript, {
    required List<WalletModel> wallets,
    String? defaultWalletId,
  }) async =>
      parseSync(transcript, wallets: wallets, defaultWalletId: defaultWalletId);

  ParsedVoiceTransaction parseSync(
    String transcript, {
    required List<WalletModel> wallets,
    String? defaultWalletId,
    List<SpokenHabit> habits = const [],
    DateTime? now,
  }) => understand(
    transcript,
    wallets: wallets,
    defaultWalletId: defaultWalletId,
    habits: habits,
    now: now,
  ).first;

  /// Memilih yang paling masuk akal dari semua kemungkinan yang didengar
  /// ponsel, bukan selalu yang pertama.
  VoiceReading hear(
    List<String> heard, {
    required List<WalletModel> wallets,
    String? defaultWalletId,
    List<SpokenHabit> habits = const [],
    DateTime? now,
  }) {
    final texts = <String>{
      for (final text in heard)
        if (text.trim().isNotEmpty) text.trim(),
    }.take(8).toList();
    if (texts.length < 2) {
      return understand(
        texts.firstOrNull ?? '',
        wallets: wallets,
        defaultWalletId: defaultWalletId,
        habits: habits,
        now: now,
      );
    }

    final readings = [
      for (final text in texts)
        understand(
          text,
          wallets: wallets,
          defaultWalletId: defaultWalletId,
          habits: habits,
          now: now,
        ),
    ];
    var best = 0;
    var bestScore = double.negativeInfinity;
    for (var i = 0; i < readings.length; i++) {
      final score = _plausibility(readings[i]) - i * 0.3;
      if (score > bestScore) {
        bestScore = score;
        best = i;
      }
    }

    final chosen = readings[best];
    if (chosen.items.length != 1 || !chosen.hasAmount) return chosen;
    final others = <double>{
      ...chosen.first.otherAmounts,
      for (final r in readings)
        if (r.items.length == 1 && r.hasAmount && !r.first.isAmountGuess)
          r.first.amount,
    }..remove(chosen.first.amount);
    return VoiceReading(
      transcript: chosen.transcript,
      items: [chosen.first.copyWith(otherAmounts: others.take(3).toList())],
    );
  }

  double _plausibility(VoiceReading reading) {
    var score = 0.0;
    for (final item in reading.items) {
      var part = 0.0;
      if (item.hasAmount) part += item.isAmountGuess ? 2 : 4;
      if (item.hasAmount && item.amount % 100 != 0) part -= 1;
      if (!item.categoryId.startsWith('other')) part += 1;
      if (item.hasOwnWallet) part += item.missingWallet == null ? 1 : 0.3;
      if (item.hasOwnType) part += 0.4;
      if (item.hasOwnTitle) part += 0.4;
      const modest = {'food', 'transport', 'groceries'};
      if (modest.contains(item.categoryId) && item.amount >= 1e7) part -= 2;
      score += part;
    }
    return score / reading.items.length;
  }

  /// Menggabungkan ucapan susulan. "Kopi kenangan" lalu "dua puluh delapan
  /// ribu" menjadi satu transaksi, begitu juga "bukan, tiga puluh ribu".
  VoiceReading followUp(
    VoiceReading before,
    VoiceReading next, {
    required List<WalletModel> wallets,
    String? defaultWalletId,
    List<SpokenHabit> habits = const [],
    DateTime? now,
  }) {
    if (before.transcript.isEmpty) return next;
    if (next.transcript.isEmpty) return before;
    if (next.items.length > 1) return next;

    final old = before.items.last;
    final fresh = next.first;
    final joined = '${before.transcript}, ${next.transcript}';

    if (!old.hasAmount) {
      final repeats =
          fresh.hasAmount &&
          fresh.hasOwnTitle &&
          VoiceWords.alike(fresh.title, old.title) >= 0.7;
      if (repeats) return next;
      return understand(
        '${before.transcript} ${next.transcript}',
        wallets: wallets,
        defaultWalletId: defaultWalletId,
        habits: habits,
        now: now,
      );
    }

    // Kalimat baru yang lengkap menggantikan yang lama.
    if (fresh.hasOwnTitle) return next;
    final merged = old.copyWith(
      rawTranscript: joined,
      amount: fresh.hasAmount ? fresh.amount : null,
      isAmountGuess: fresh.hasAmount ? fresh.isAmountGuess : null,
      otherAmounts: fresh.hasAmount ? [old.amount] : null,
      sourceWalletId: fresh.hasOwnWallet ? fresh.sourceWalletId : null,
      hasOwnWallet: old.hasOwnWallet || fresh.hasOwnWallet,
      occurredAt: fresh.occurredAt,
    );
    return VoiceReading(
      transcript: joined,
      items: [...before.items.take(before.items.length - 1), merged],
    );
  }

  VoiceReading understand(
    String transcript, {
    required List<WalletModel> wallets,
    String? defaultWalletId,
    List<SpokenHabit> habits = const [],
    DateTime? now,
  }) {
    final trimmed = transcript.trim();
    final finder = WalletFinder(wallets, defaultWalletId: defaultWalletId);
    if (trimmed.isEmpty) {
      return VoiceReading(
        transcript: '',
        items: [
          ParsedVoiceTransaction(
            rawTranscript: '',
            type: TransactionType.expense,
            amount: 0,
            title: '',
            categoryId: 'food',
            sourceWalletId: finder.fallback?.id,
            confidence: 0,
          ),
        ],
      );
    }
    return _Sentence(
      trimmed,
      finder: finder,
      habits: habits,
      now: now ?? DateTime.now(),
    ).read();
  }
}

enum _Role { price, total, reduced, discount, fee, handed, change, correction }

class _Heard {
  _Heard(this.amount, this.role);
  final SpokenAmount amount;
  final _Role role;
}

/// Bagian kalimat untuk satu transaksi.
class _Part {
  _Part(
    this.from,
    this.value, {
    this.isGuess = false,
    this.mayBeMillions = false,
  });

  int from;
  int to = 0;
  double value;
  bool isGuess;

  /// "1.200" tanpa "ribu" bisa berarti sejuta dua ratus.
  final bool mayBeMillions;
  double discount = 0;
  final List<double> others = [];
}

class _Sentence {
  _Sentence(
    this.transcript, {
    required this.finder,
    required this.habits,
    required this.now,
  }) : words = VoiceWords.split(VoiceWords.repair(transcript));

  final String transcript;
  final WalletFinder finder;
  final List<SpokenHabit> habits;
  final DateTime now;
  final List<VoiceWord> words;

  late final List<String> keys = [for (final w in words) w.key];
  late final SpokenNumberReader numbers = SpokenNumberReader(words);
  late final SpokenDate date = SpokenDateReader(words, now).read();

  /// Kata yang sudah punya arti sendiri sehingga tidak masuk judul.
  final Set<int> used = {};
  final Set<int> amountWords = {};
  late final List<WalletMention> mentions;

  static const _fillers = {
    'eh', 'em', 'emm', 'hmm', 'hm', 'anu', 'dong', 'deh', 'sih', 'nih', //
    'tuh', 'ya', 'yah', 'kok', 'gitu', 'oh', 'oke', 'ok', 'okay', 'lah', //
    'nah', 'loh', 'kan', 'aja', 'doang', 'kayak', 'ehm', 'euh', 'e', 'a', //
    'um', 'uh', 'mm', 'cuma', 'cuman', 'sekitar', 'kira', 'kurang', 'lebih',
  };

  static const _corrections = {
    'eh', 'bukan', 'salah', 'maksudnya', 'maksudku', 'maksud', 'ralat', //
    'koreksi', 'sori', 'sorry', 'maaf', 'ganti', 'harusnya', 'bukannya', //
    'enggak', 'nggak', 'gak', 'ga', 'tidak', 'ding',
  };

  static const _joiners = {
    'sama', 'dan', 'terus', 'trus', 'lalu', 'plus', 'tambah', 'kemudian', //
    'juga', 'abis', 'habis', 'itu', 'ditambah', 'serta', 'sekalian',
  };

  static const _discountWords = {
    'diskon', 'potongan', 'voucher', 'voucer', 'vocer', 'foucher', 'promo', //
    'hemat', 'kupon', 'dipotong', 'potong', 'korting', 'discount', 'disc',
  };
  static const _changeWords = {
    'kembali', 'kembalian', 'kembaliannya', 'kembalinya', 'susuk', 'sisa', //
    'sisanya', 'angsulan',
  };
  static const _totalWords = {
    'total',
    'totalnya',
    'jumlahnya',
    'semuanya',
    'semua',
    'totalan',
  };
  static const _reducedWords = {'jadi', 'jadinya'};
  static const _feeWords = {
    'admin', 'adminnya', 'ongkir', 'ongkirnya', 'pajak', 'ppn', 'tip', //
    'tipnya', 'layanan', 'penanganan',
  };
  static const _handedWords = {'uangnya', 'duitnya', 'uang', 'duit'};
  static const _eachWords = {
    'masing', 'satunya', 'satuannya', 'satuan', '@', 'tiap', 'setiap', //
    'per', 'perorang', 'seorang', 'seporsi', 'segelas', 'sebungkus', //
    'sebotol', 'sebiji', 'sebijinya', 'sekilo', 'selembar', 'seporsinya', //
    'perporsi', 'perbungkus', 'sekotak', 'seliter', 'sebuah', 'sepotong',
  };

  static const _rideWords = {'narik', 'ngojek', 'ngojol'};
  static const _rideCostWords = {
    'modal', 'bensin', 'pertalite', 'pertamax', 'bbm', 'oli', 'ban', //
    'servis', 'service', 'kuota', 'parkir', 'makan', 'sewa', 'bayar', //
    'beli', 'isi', 'potongan', 'bengkel',
  };

  static const _incomeCues = {
    'gaji', 'gajian', 'honor', 'terima', 'diterima', 'nerima', 'dapat', //
    'dapet', 'dapetin', 'dikasih', 'dikasi', 'diberi', 'ditransfer', 'ditf', //
    'dikirim', 'dikirimin', 'dikirimi', 'pemasukan', 'pendapatan', //
    'penghasilan', 'cair', 'refund', 'cashback', 'bonus', 'thr', 'komisi', //
    'dividen', 'jual', 'kejual', 'terjual', 'laku', 'menang', 'omzet', //
    'omset', 'freelance', 'untung', 'jualan', 'hasil', 'proyek', 'project', //
    'upah', 'bayaran', 'kiriman', 'angpao', 'angpau', 'insentif', //
    'dibalikin', 'dilunasi', 'tunjangan', 'cuan', 'rejeki', 'rezeki',
  };
  static const _expenseCues = {
    'beli', 'beliin', 'belikan', 'belanja', 'bayar', 'bayarin', 'jajan', //
    'makan', 'minum', 'ngopi', 'isi', 'ongkos', 'naik', 'sewa', 'servis', //
    'service', 'cuci', 'traktir', 'nraktir', 'kasih', 'ngasih', 'ngasi', //
    'kirim', 'sedekah', 'infak', 'infaq', 'zakat', 'donasi', 'sumbangan', //
    'nyumbang', 'patungan', 'keluar', 'pengeluaran', 'lunasi', 'lunasin', //
    'cicil', 'cicilan', 'nyicil', 'langganan', 'nonton', 'modal', 'bahan', //
    'biaya', 'minjemin', 'pinjemin', 'sarapan', 'parkir', 'bensin', //
    'tagihan', 'tiket', 'ambil', 'nabung', 'balikin', 'habis', 'token', //
    'kopi', 'pesan', 'pesen', 'order', 'cukur', 'potong', 'laundry',
  };

  static const _leading = {
    'tadi', 'barusan', 'baru', 'aja', 'saja', 'aku', 'saya', 'gue', 'gua', //
    'gw', 'mau', 'catat', 'catatkan', 'catetin', 'catet', 'tolong', 'beli', //
    'beliin', 'belikan', 'bayar', 'bayarin', 'habis', 'abis', 'keluar', //
    'keluarin', 'pengeluaran', 'pemasukan', 'pendapatan', 'buat', 'untuk', //
    'sebesar', 'senilai', 'seharga', 'harga', 'harganya', 'total', 'dapat', //
    'dapet', 'terima', 'nerima', 'diterima', 'dibayar', 'masuk', 'uang', //
    'duit', 'pesan', 'pesen', 'dan', 'sama', 'terus', 'trus', 'lalu', //
    'plus', 'tambah', 'juga', 'itu', 'ada', 'di', 'yang', 'kemudian', //
    'sekalian', 'pas', 'waktu', 'serta', 'ditambah', 'dengan', 'udah', //
    'sudah', 'lagi', 'kita', 'kami', 'tuh', 'bukan', 'bukannya', 'salah', //
    'maksudnya', 'maksudku', 'ralat', 'koreksi', 'maaf', 'sori', 'sorry', //
    'harusnya', 'enggak', 'nggak', 'gak', 'ga', 'jadi', 'jadinya',
  };
  static const _trailing = {
    'pakai', 'pake', 'pakek', 'lewat', 'via', 'dengan', 'dari', 'ke', 'di', //
    'masuk', 'sebesar', 'senilai', 'seharga', 'harga', 'harganya', 'buat', //
    'untuk', 'rp', 'rupiah', 'bayar', 'bayarnya', 'dibayar', 'total', //
    'totalnya', 'jadi', 'jadinya', 'habis', 'abis', 'kena', 'cuma', 'dan', //
    'sama', 'terus', 'trus', 'lalu', 'saja', 'per', 'masing', 'satunya', //
    'satuannya', 'satuan', 'scan', 'metode', 'yang', 'sekitar', 'tambah', //
    'plus', 'saldo', 'uang', 'juga', 'itu', 'udah', 'sudah', 'semuanya', //
    'semua', 'jumlahnya',
  };

  VoiceReading read() {
    used.addAll(date.used);
    final amounts = numbers.read(skip: date.used);
    for (final a in amounts) {
      for (var i = a.from; i < a.to; i++) {
        amountWords.add(i);
      }
    }
    used.addAll(amountWords);
    mentions = finder.find(words, skip: used);

    final whole = _kindOf(0, words.length);
    if (whole.type == TransactionType.transfer) {
      final heard = _roles(amounts);
      final price =
          heard
              .where((h) => h.role != _Role.fee && h.role != _Role.change)
              .lastOrNull ??
          heard.firstOrNull;
      return VoiceReading(
        transcript: transcript,
        items: [_transfer(whole, price?.amount)],
      );
    }

    final parts = _parts(_roles(amounts));
    final items = <ParsedVoiceTransaction>[];
    for (final part in parts) {
      items.add(_item(part, parts, items.lastOrNull));
    }
    return VoiceReading(transcript: transcript, items: items);
  }

  // ---------------------------------------------------------------- Nominal

  bool _isContent(int i) =>
      !used.contains(i) &&
      !_fillers.contains(keys[i]) &&
      !_joiners.contains(keys[i]) &&
      !_leading.contains(keys[i]) &&
      !_trailing.contains(keys[i]) &&
      !_corrections.contains(keys[i]) &&
      !mentions.any((m) => i >= m.from && i < m.to);

  bool _hasContent(int from, int to) {
    for (var i = from; i < to; i++) {
      if (_isContent(i)) return true;
    }
    return false;
  }

  static bool _isDiscount(String word) =>
      _discountWords.contains(word) ||
      word.length > 5 && VoiceWords.alike(word, 'voucher') >= 0.75;

  List<_Heard> _roles(List<SpokenAmount> amounts) {
    final heard = <_Heard>[];
    var start = 0;
    for (final amount in amounts) {
      final lead = [
        for (var i = start; i < amount.from; i++)
          if (!date.used.contains(i)) keys[i],
      ];
      final near = lead.length > 3 ? lead.sublist(lead.length - 3) : lead;
      // "25 ribu semuanya", tetapi bukan "5 ribu total 25 ribu".
      final after = identical(amount, amounts.last) && amount.to < keys.length
          ? keys[amount.to]
          : '';
      final hasPrice = heard.any((h) => h.role == _Role.price);

      _Role role() {
        if (near.any(_isDiscount)) return _Role.discount;
        if (hasPrice || lead.any(_handedWords.contains)) {
          if (near.any(_changeWords.contains)) return _Role.change;
        }
        if (heard.isNotEmpty) {
          final isLargest = heard.every((h) => h.amount.value <= amount.value);
          if (near.any(_totalWords.contains) ||
              isLargest && _totalWords.contains(after)) {
            return _Role.total;
          }
          if (near.any(_reducedWords.contains) &&
              !_hasContent(start, amount.from - 1)) {
            return _Role.reduced;
          }
          if (lead.any(_corrections.contains)) return _Role.correction;
          if (near.any(_feeWords.contains) && lead.length <= 4) {
            return _Role.fee;
          }
          final isHanded =
              near.any(_handedWords.contains) ||
              near.any((w) => w == 'bayar' || w == 'dibayar') &&
                  !_hasContent(start, amount.from);
          if (isHanded && amount.value > heard.last.amount.value) {
            return _Role.handed;
          }
        }
        return _Role.price;
      }

      final found = role();
      if (found != _Role.price && found != _Role.correction) {
        // Kata penandanya tidak perlu masuk judul.
        const marks = {
          ..._discountWords, ..._changeWords, ..._totalWords, //
          ..._reducedWords, ..._feeWords, ..._handedWords, 'biaya', 'kirim', //
          'ongkos', 'pakai', 'pake', 'dapat', 'dapet', 'ada', 'bayar',
        };
        for (var i = amount.from - 1; i >= start; i--) {
          if (!marks.contains(keys[i]) &&
              !_fillers.contains(keys[i]) &&
              !_isDiscount(keys[i])) {
            break;
          }
          used.add(i);
        }
        if (_totalWords.contains(after)) used.add(amount.to);
        // "hemat 75 ribu pakai voucher"
        for (var i = amount.to; i < keys.length && i < amount.to + 3; i++) {
          if (!_isDiscount(keys[i])) continue;
          used.addAll([for (var j = amount.to; j <= i; j++) j]);
        }
      }
      heard.add(_Heard(amount, found));
      start = amount.to;
    }
    return heard;
  }

  List<_Part> _parts(List<_Heard> heard) {
    final prices = [
      for (final h in heard)
        if (h.role == _Role.price || h.role == _Role.correction) h,
    ];

    final parts = <_Part>[];
    // "20 ribu buat kopi, 15 ribu buat roti": nominal di depan bendanya.
    final leadsWithAmount =
        prices.length > 1 &&
        !_hasContent(0, prices.first.amount.from) &&
        _hasContent(prices.last.amount.to, words.length);

    var start = 0;
    for (var k = 0; k < prices.length; k++) {
      final (amount, role) = (prices[k].amount, prices[k].role);
      final (value, unitPrice) = _timesQuantity(amount, start);
      final from = k == 0 ? 0 : start;
      final hasContent = leadsWithAmount
          ? true
          : _hasContent(from, amount.from) || k == 0;

      if (role == _Role.correction && parts.isNotEmpty) {
        final old = parts.last;
        for (var i = start; i < amount.from; i++) {
          if (_corrections.contains(keys[i])) used.add(i);
        }
        if (hasContent) {
          // Barangnya ikut dibetulkan.
          for (var i = old.from; i < start; i++) {
            used.add(i);
          }
          parts.removeLast();
        } else {
          old
            ..others.insert(0, old.value)
            ..value = value
            ..isGuess = amount.isGuess;
          start = _partEnd(amount.to);
          old.to = start;
          continue;
        }
      } else if (!hasContent && parts.isNotEmpty) {
        final old = parts.last;
        final joined = [
          for (var i = start; i < amount.from; i++) keys[i],
        ].any(_joiners.contains);
        // "kopi 20 ribu sama 5 ribu" dijumlah; "20 ribu, 25 ribu" diralat.
        old
          ..others.insert(0, old.value)
          ..value = joined ? old.value + value : value;
        start = _partEnd(amount.to);
        old.to = start;
        continue;
      }

      final part = _Part(
        leadsWithAmount ? amount.from : from,
        value,
        isGuess: amount.isGuess,
        mayBeMillions:
            !amount.hasScale &&
            !amount.isGuess &&
            value > 1000 &&
            value < 10000,
      );
      if (unitPrice != null) part.others.add(unitPrice);
      start = _partEnd(amount.to);
      part.to = start;
      if (leadsWithAmount && parts.isNotEmpty) parts.last.to = amount.from;
      parts.add(part);
    }

    _applyTotals(heard, parts);
    if (parts.isEmpty) parts.add(_Part(0, 0));
    parts.first.from = 0;
    parts.last.to = words.length;
    return parts;
  }

  /// Kata sesudah nominal yang masih milik transaksi itu: dompet, tanggal,
  /// dan tempat sebelum kata sambung.
  int _partEnd(int at) {
    var end = at;
    while (end < words.length) {
      final mention = mentions
          .where((m) => m.from >= end && m.from <= end + 1)
          .firstOrNull;
      if (mention != null &&
          (mention.from == end || mention.preposition == keys[end])) {
        end = mention.to;
        continue;
      }
      if (date.used.contains(end) || _fillers.contains(keys[end])) {
        end++;
        continue;
      }
      if (const {'di', 'buat', 'untuk'}.contains(keys[end])) {
        var join = end + 1;
        while (join < words.length &&
            !amountWords.contains(join) &&
            !_joiners.contains(keys[join])) {
          join++;
        }
        if (join < words.length && _joiners.contains(keys[join])) return join;
      }
      break;
    }
    return end;
  }

  /// "Dua kopi masing-masing 15 ribu" dan "3 x 10 ribu".
  (double, double?) _timesQuantity(SpokenAmount amount, int start) {
    final before = amount.from - 1;
    if (before > start && const {'kali', 'x'}.contains(keys[before])) {
      for (var i = start; i < before; i++) {
        final n = numbers.smallNumberAt(i);
        if (n != null && n.$2 == before && n.$1 > 1) {
          used.addAll([for (var j = i; j <= before; j++) j]);
          return (amount.value * n.$1, amount.value);
        }
      }
    }
    if (amount.to < keys.length &&
        const {'kali', 'x'}.contains(keys[amount.to])) {
      final n = numbers.smallNumberAt(amount.to + 1);
      if (n != null && n.$1 > 1) {
        used.addAll([for (var j = amount.to; j < n.$2; j++) j]);
        return (amount.value * n.$1, amount.value);
      }
    }

    int? each;
    for (var i = amount.from - 1; i >= start && i >= amount.from - 3; i--) {
      if (_eachWords.contains(keys[i])) each = i;
    }
    if (each == null &&
        amount.to < keys.length &&
        _eachWords.contains(keys[amount.to])) {
      each = amount.to;
    }
    if (each == null) return (amount.value, null);

    final isAfter = each >= amount.to;
    used.add(each);
    if (isAfter && each + 1 < keys.length) {
      if (_eachWords.contains(keys[each + 1]) ||
          keys[each] == 'per' && numbers.isCounted(each + 1)) {
        used.add(each + 1);
      }
    } else if (!isAfter) {
      used.addAll([for (var i = each; i < amount.from; i++) i]);
    }
    for (var i = start; i < amount.from; i++) {
      if (used.contains(i)) continue;
      final n = numbers.smallNumberAt(i);
      if (n != null && n.$1 > 1 && n.$1 < 100) {
        return (amount.value * n.$1, amount.value);
      }
    }
    return (amount.value, null);
  }

  void _applyTotals(List<_Heard> heard, List<_Part> parts) {
    double? valueOf(_Role role) =>
        heard.where((h) => h.role == role).lastOrNull?.amount.value;

    final fees = heard
        .where((h) => h.role == _Role.fee)
        .fold(0.0, (sum, h) => sum + h.amount.value);
    if (fees > 0 && parts.isNotEmpty) {
      parts.last
        ..others.insert(0, parts.last.value)
        ..value += fees;
    }

    final handed = valueOf(_Role.handed);
    final change = valueOf(_Role.change);
    if (parts.isEmpty && handed != null) {
      parts.add(_Part(0, handed - (change ?? 0)));
    }

    final total = valueOf(_Role.total);
    if (total != null) {
      final sum = parts.fold(0.0, (s, p) => s + p.value);
      if (parts.isEmpty) {
        parts.add(_Part(0, total));
      } else if ((sum - total).abs() >= 1) {
        // Jumlahnya tidak cocok, jadi yang dipercaya totalnya.
        final merged = _Part(0, total)..others.add(sum);
        parts
          ..clear()
          ..add(merged);
      }
    }

    final reduced = valueOf(_Role.reduced);
    if (reduced != null && parts.isNotEmpty) {
      final part = parts.last;
      if (part.value > reduced) part.discount = part.value - reduced;
      part
        ..others.insert(0, part.value)
        ..value = reduced;
    }

    var discount = valueOf(_Role.discount);
    if (parts.isEmpty) {
      if (discount != null) parts.add(_Part(0, discount));
      return;
    }
    final part = parts.last;
    if (discount == null) {
      final percent = _percentOff();
      if (percent != null) discount = part.value * percent / 100;
    }
    if (discount == null || part.discount > 0) return;
    final paid = keys.contains('hemat') || reduced != null || total != null;
    part.discount = discount;
    if (!paid && discount < part.value) {
      part
        ..others.insert(0, part.value)
        ..value -= discount;
    }
  }

  /// "Diskon 20 persen"
  double? _percentOff() {
    for (var i = 0; i < words.length; i++) {
      final n = numbers.smallNumberAt(i);
      if (n == null || n.$1 >= 100 || n.$2 >= keys.length) continue;
      if (keys[n.$2] != 'persen' && keys[n.$2] != '%') continue;
      final hasMark = [
        for (var j = i - 2; j <= n.$2 + 1; j++)
          if (j >= 0 && j < keys.length) keys[j],
      ].any(_discountWords.contains);
      if (!hasMark) continue;
      for (var j = i - 2; j <= n.$2 + 1; j++) {
        if (j < 0 || j >= keys.length) continue;
        if (j >= i && j <= n.$2 || _discountWords.contains(keys[j])) {
          used.add(j);
        }
      }
      return n.$1.toDouble();
    }
    return null;
  }

  // ------------------------------------------------------------------ Jenis

  _Kind _kindOf(int from, int to) {
    final range = [
      for (var i = from; i < to; i++)
        if (!amountWords.contains(i)) i,
    ];
    final said = [for (final i in range) keys[i]];
    final text = ' ${said.join(' ')} ';
    bool has(String phrase) => text.contains(' $phrase ');
    final own = [
      for (final m in mentions)
        if (m.from >= from && m.to <= to) m,
    ];

    const transfer = _Kind(TransactionType.transfer);
    const income = _Kind(TransactionType.income);
    const expense = _Kind(TransactionType.expense);

    if (RegExp(
      r' (?:tarik|narik|ambil|ngambil|tarikan) (?:tunai|uang|duit|cash|atm) ',
    ).hasMatch(text)) {
      return transfer.as(_Move.withdraw);
    }
    if (RegExp(r' (?:setor|nyetor) (?:tunai|uang|duit|cash) ').hasMatch(text)) {
      return transfer.as(_Move.deposit);
    }
    // "Narik 150 ribu" itu hasil driver ojol, "bensin narik 30 ribu" modalnya,
    // dan "ngojek ke kantor" ongkos penumpang.
    final ride = said.indexWhere(_rideWords.contains);
    if (ride >= 0) {
      final goesSomewhere =
          said[ride] == 'ngojek' &&
          ride + 1 < said.length &&
          said[ride + 1] == 'ke';
      return goesSomewhere || said.any(_rideCostWords.contains)
          ? expense
          : income;
    }
    final moves = said.any(
      (word) =>
          const {'pindah', 'geser', 'mutasi', 'mindahin'}.contains(word) ||
          word.length > 6 &&
              (VoiceWords.alike(word, 'pindahin') > 0.8 ||
                  VoiceWords.alike(word, 'pindahkan') > 0.8),
    );
    if (moves && (own.isNotEmpty || has('saldo'))) return transfer;

    final topUp = _topUpTarget(from, to);
    if (topUp != null) {
      final (target, names) = topUp;
      if (target != null || names.isEmpty) {
        final fillsBalance = has('isi saldo') || has('isi ulang saldo');
        if (fillsBalance && target == null && !has('dari')) return income;
        return transfer.as(_Move.topUp, target);
      }
      return expense;
    }

    final sends = said.any(
      const {'transfer', 'tf', 'trf', 'kirim', 'nabung', 'tabung'}.contains,
    );
    if (sends) {
      final receives = said.any(
        const {
          'terima', 'nerima', 'dapat', 'dapet', 'ditransfer', 'ditf', //
          'dikirim', 'dikirimin', 'masuk',
        }.contains,
      );
      if (receives || _isFromSomeone(from, to)) return income;
      final target = own.where((m) => m.preposition == 'ke').firstOrNull;
      if (target != null &&
          target.wallet != null &&
          !_isFollowedByName(target)) {
        return transfer;
      }
      return expense;
    }

    if (RegExp(
      r' (?:uang|duit) (?:saku|jajan|masuk|dari|kiriman)(?: \S+)? ',
    ).hasMatch(text)) {
      if (has('uang masuk') || _isFromSomeone(from, to)) return income;
    }
    if (RegExp(
      r' (?:masuk (?:rekening|saldo)|saldo masuk|bunga (?:bank|deposito|tabungan)|(?:utang|hutang|piutang) dibayar|dibayar (?:klien|client|bos|kantor|oleh)) ',
    ).hasMatch(text)) {
      return income;
    }
    for (var i = 0; i < said.length; i++) {
      final word = said[i];
      if (word == 'dibayar') {
        final next = i + 1 < said.length ? said[i + 1] : '';
        if (i == 0 && !WalletFinder.payWords.contains(next)) return income;
        continue;
      }
      if (_expenseCues.contains(word)) return expense;
      if (_incomeCues.contains(word)) return income;
    }
    // Kata kerjanya salah dengar sedikit, misalnya "ikasi" atau "refun".
    for (final word in said.where((w) => w.length > 4)) {
      bool isClose(String cue) =>
          cue.length > 4 && VoiceWords.alike(word, cue) >= 0.83;
      if (_expenseCues.any(isClose)) return expense;
      if (_incomeCues.any(isClose)) return income;
    }
    return const _Kind(TransactionType.expense, isExplicit: false);
  }

  /// Tujuan "top up": dompet sendiri, atau nama lain seperti permainan.
  (WalletMention?, List<String>)? _topUpTarget(int from, int to) {
    for (var i = from; i < to; i++) {
      var at = -1;
      if (keys[i] == 'top' && i + 1 < to && keys[i + 1] == 'up') at = i + 2;
      if (keys[i] == 'topup') at = i + 1;
      if (keys[i] == 'isi') {
        if (i + 1 < to && keys[i + 1] == 'saldo') at = i + 2;
        if (i + 2 < to && keys[i + 1] == 'ulang' && keys[i + 2] == 'saldo') {
          at = i + 3;
        }
        final filled = mentions
            .where((m) => m.from == i + 1 && m.type == WalletType.ewallet)
            .firstOrNull;
        if (filled != null) return (filled, const []);
      }
      if (at < 0) continue;

      final names = <String>[];
      for (var j = at; j < to; j++) {
        final mention = mentions
            .where((m) => m.from <= j && j < m.to)
            .firstOrNull;
        if (mention != null) {
          final isTarget =
              names.isEmpty &&
              (j == at || !mention.isPayment && !mention.isSource);
          if (isTarget) return (mention, names);
          j = mention.to - 1;
          continue;
        }
        if (used.contains(j) || amountWords.contains(j)) continue;
        if (const {'dari', 'pakai', 'pake', 'lewat', 'via'}.contains(keys[j])) {
          break;
        }
        if (_isContent(j) && keys[j] != 'saldo') names.add(keys[j]);
      }
      final target = mentions
          .where((m) => m.from >= at && m.preposition == 'ke')
          .firstOrNull;
      return (names.isEmpty ? target : null, names);
    }
    return null;
  }

  /// "dari ibu", bukan "dari BCA".
  bool _isFromSomeone(int from, int to) {
    for (var i = from; i < to - 1; i++) {
      if (keys[i] != 'dari') continue;
      final isWallet = mentions.any(
        (m) => m.from == i + 1 || m.from <= i + 1 && m.to > i + 1,
      );
      if (!isWallet && !used.contains(i + 1)) return true;
    }
    return false;
  }

  /// "transfer ke BCA Andi" adalah rekening orang lain.
  bool _isFollowedByName(WalletMention mention) =>
      mention.to < words.length && _isContent(mention.to);

  // ------------------------------------------------------------- Transaksi

  ParsedVoiceTransaction _transfer(_Kind kind, SpokenAmount? amount) {
    WalletMention? source;
    WalletMention? target = kind.target;
    for (final m in mentions) {
      if (identical(m, target)) continue;
      if (m.isTarget) {
        target ??= m;
      } else if (m.isSource || m.isPayment) {
        source ??= m;
      }
    }
    final wallets = finder.wallets;
    var from = source?.wallet;
    var to = target?.wallet;
    final loose = mentions
        .where((m) => !identical(m, source) && !identical(m, target))
        .firstOrNull
        ?.wallet;

    switch (kind.move) {
      case _Move.withdraw:
        to = finder.firstOf(WalletType.cash);
        from ??= loose?.type == WalletType.cash ? null : loose;
        from ??= finder.firstOf(WalletType.bank);
      case _Move.deposit:
        from = finder.firstOf(WalletType.cash);
        to ??= loose?.type == WalletType.cash ? null : loose;
        to ??= finder.firstOf(WalletType.bank);
      case _Move.topUp:
        to ??= finder.firstOf(WalletType.ewallet);
        from ??= [
          finder.firstOf(WalletType.cash),
          finder.firstOf(WalletType.bank),
          ...wallets,
        ].nonNulls.where((w) => w.id != to?.id).firstOrNull;
      case _Move.none:
        if (from == null && to != null) from = loose;
        if (to == null && from != null) to = loose;
    }
    from ??= finder.fallback;
    if (to == null || to.id == from?.id) {
      to = wallets.where((w) => w.id != from?.id).firstOrNull;
    }

    final brand = target?.label;
    final title = switch (kind.move) {
      _Move.withdraw => 'Tarik Tunai',
      _Move.deposit => 'Setor Tunai',
      _Move.topUp => 'Top Up ${brand ?? to?.name ?? 'Saldo'}',
      _Move.none => to == null ? 'Transfer Saldo' : 'Transfer ke ${to.name}',
    };
    return ParsedVoiceTransaction(
      rawTranscript: transcript,
      type: TransactionType.transfer,
      amount: amount?.value ?? 0,
      title: title,
      categoryId: 'other_expense',
      sourceWalletId: from?.id,
      destinationWalletId: to?.id,
      confidence: amount == null ? 0.4 : 0.9,
      isTopUp: kind.move == _Move.topUp,
      detectedBrandHint: brand,
      occurredAt: date.date,
      isAmountGuess: amount?.isGuess ?? false,
      hasOwnTitle: true,
      hasOwnWallet: mentions.isNotEmpty,
      hasOwnType: true,
      missingWallet: [
        source,
        target,
      ].nonNulls.where((m) => m.wallet == null).firstOrNull?.label,
    );
  }

  ParsedVoiceTransaction _item(
    _Part part,
    List<_Part> parts,
    ParsedVoiceTransaction? previous,
  ) {
    var kind = _kindOf(part.from, part.to);
    if (!kind.isExplicit && previous?.type == TransactionType.income) {
      kind = const _Kind(TransactionType.income, isExplicit: false);
    }
    // Transfer hanya dikenali dari kalimat utuh.
    final type = kind.type == TransactionType.income
        ? TransactionType.income
        : TransactionType.expense;

    final mention = _paidWith(part, parts, type);
    final wallet = mention?.wallet ?? finder.fallback;

    final titled = _title(part);
    final spoken = [
      for (var i = part.from; i < part.to; i++)
        if (!amountWords.contains(i) &&
            !date.used.contains(i) &&
            !mentions.any(
              (m) => i >= m.from && i < m.to && m.preposition != '',
            ))
          keys[i],
    ];
    final habit = _habit(titled, type);
    final fallback = type == TransactionType.income
        ? 'other_income'
        : 'other_expense';
    final usual = habit?.categoryId;
    final category =
        (usual == fallback ? null : usual) ??
        (type == TransactionType.income
            ? VoiceLexicon.incomeCategory(spoken)
            : VoiceLexicon.expenseCategory(spoken)) ??
        fallback;

    final title =
        habit?.title ??
        (titled.isEmpty ? CategoryCatalog.byId(category).label : titled);

    var confidence = 0.0;
    if (part.value > 0) confidence += part.isGuess ? 0.35 : 0.55;
    if (titled.isNotEmpty) confidence += 0.2;
    if (mention?.wallet != null) confidence += 0.15;
    if (category != fallback) confidence += 0.1;

    const modest = {'food', 'transport', 'groceries'};
    final others = <double>{
      ...part.others,
      if (part.mayBeMillions && !modest.contains(category)) part.value * 1000,
    }..remove(part.value);
    return ParsedVoiceTransaction(
      rawTranscript: transcript,
      type: type,
      amount: part.value,
      title: title,
      categoryId: category,
      sourceWalletId: wallet?.id,
      confidence: confidence.clamp(0.0, 1.0),
      detectedBrandHint: mention?.label,
      occurredAt: date.date,
      discountAmount: part.discount,
      otherAmounts: others.where((v) => v > 0).take(3).toList(),
      isAmountGuess: part.isGuess,
      hasOwnTitle: titled.isNotEmpty,
      hasOwnWallet: mention != null,
      hasOwnType: kind.isExplicit,
      missingWallet: mention != null && mention.wallet == null
          ? mention.label
          : null,
    );
  }

  WalletMention? _paidWith(
    _Part part,
    List<_Part> parts,
    TransactionType type,
  ) {
    WalletMention? pick(Iterable<WalletMention> among) {
      WalletMention? best;
      var bestRank = -1;
      for (final m in among) {
        final isIncome = type == TransactionType.income;
        if (!isIncome && m.isTarget && _isFollowedByName(m)) continue;
        final rank = isIncome
            ? (m.isTarget ? 3 : (m.isPayment ? 2 : (m.isSource ? 0 : 1)))
            : (m.isPayment ? 3 : (m.isSource ? 2 : 1));
        if (rank >= bestRank) {
          best = m;
          bestRank = rank;
        }
      }
      return best;
    }

    final own = pick(
      mentions.where((m) => m.from >= part.from && m.to <= part.to),
    );
    if (own != null || parts.length == 1) return own;
    // "kopi 20 ribu sama roti 15 ribu pakai GoPay" berlaku untuk keduanya.
    final last = pick(mentions.where((m) => m.from >= parts.last.from));
    return last ?? pick(mentions.where((m) => m.to <= parts.first.to));
  }

  SpokenHabit? _habit(String title, TransactionType type) {
    if (title.length < 3) return null;
    final sound = VoiceWords.sound(title);
    final digits = title.replaceAll(RegExp(r'\D'), '');
    SpokenHabit? closest;
    var best = 0.86;
    for (final habit in habits) {
      if (habit.isIncome != (type == TransactionType.income)) continue;
      if ((habit.title.length - title.length).abs() > 4) continue;
      // "Semester 1" bukan "Semester 2" yang salah dengar.
      if (habit.title.replaceAll(RegExp(r'\D'), '') != digits) continue;
      if (VoiceWords.sound(habit.title) == sound) return habit;
      if (sound.length < 6) continue;
      final alike = VoiceWords.alike(habit.title, title);
      if (alike > best) {
        best = alike;
        closest = habit;
      }
    }
    return closest;
  }

  // ----------------------------------------------------------------- Judul

  static const _keepWithMoney = {
    'saku', 'jajan', 'kos', 'sekolah', 'makan', 'lembur', 'kas', 'sampah', //
    'muka', 'kuliah', 'pangkal',
  };

  String _title(_Part part) {
    final left = <int>[];
    for (var i = part.from; i < part.to; i++) {
      if (used.contains(i) || _fillers.contains(keys[i])) continue;
      final mention = mentions
          .where((m) => i >= m.from && i < m.to)
          .firstOrNull;
      if (mention != null) {
        // "transfer ke BCA Andi" tetap utuh.
        if (!(mention.isTarget && _isFollowedByName(mention))) continue;
      }
      final beforeMention = mentions.any(
        (m) => m.from == i + 1 && m.preposition == keys[i],
      );
      if (beforeMention && !(keys[i] == 'ke')) continue;
      if (const {'rp', 'rupiah', 'perak'}.contains(keys[i])) continue;
      left.add(i);
    }

    while (left.isNotEmpty && _leading.contains(keys[left.first])) {
      final word = keys[left.first];
      final next = left.length > 1 ? keys[left[1]] : '';
      if ((word == 'uang' || word == 'duit') && _keepWithMoney.contains(next)) {
        break;
      }
      left.removeAt(0);
    }
    while (left.isNotEmpty && _trailing.contains(keys[left.last])) {
      final isTopUp =
          keys[left.last] == 'saldo' &&
          left.length > 1 &&
          keys[left[left.length - 2]] == 'isi';
      if (isTopUp) break;
      left.removeLast();
    }

    // "Ganti tiga puluh ribu" membetulkan nominal, "ganti oli" tidak.
    if (left.length == 1 && keys[left.first] == 'ganti') return '';
    if (left.every((i) => _unitWord.hasMatch(keys[i]))) return '';

    final title = <String>[];
    for (final i in left) {
      title.add(_cased(words[i].text, isFirst: title.isEmpty));
    }
    return title.join(' ');
  }

  static final _unitWord = RegExp(
    r'^(?:\d+|satu|dua|tiga|empat|lima|enam|tujuh|delapan|sembilan|sepuluh)$',
  );

  static const _small = {
    'di',
    'ke',
    'dari',
    'dan',
    'yang',
    'sama',
    'untuk',
    'buat',
    'dengan',
  };
  static const _acronyms = {
    'bca', 'bri', 'bni', 'bsi', 'btn', 'pln', 'pdam', 'bpjs', 'ovo', 'qris', //
    'krl', 'mrt', 'lrt', 'bbm', 'spbu', 'thr', 'atm', 'spp', 'ukt', 'pbb', //
    'stnk', 'sim', 'ac', 'tv', 'hp', 'xxi', 'cgv', 'usg', 'ktp', 'kfc', //
    'kpr', 'ipl', 'tws', 'gb', 'mb', 'art', 'sd', 'smp', 'sma', 'tk', //
    'dp', 'jne', 'rt', 'rw',
  };

  static String _cased(String word, {required bool isFirst}) {
    final lower = word.toLowerCase();
    if (_acronyms.contains(lower)) return lower.toUpperCase();
    if (!isFirst && _small.contains(lower)) return lower;
    // Merek seperti "GoFood" dan "McD" sudah punya tulisannya sendiri.
    final hasOwnCase =
        word.length > 1 &&
        word.substring(1) != word.substring(1).toLowerCase() &&
        word != word.toUpperCase();
    if (hasOwnCase) return word;
    return '${lower[0].toUpperCase()}${lower.substring(1)}';
  }
}

enum _Move { none, topUp, withdraw, deposit }

class _Kind {
  const _Kind(
    this.type, {
    this.isExplicit = true,
    this.move = _Move.none,
    this.target,
  });

  final TransactionType type;
  final bool isExplicit;
  final _Move move;
  final WalletMention? target;

  _Kind as(_Move move, [WalletMention? target]) =>
      _Kind(type, move: move, target: target);
}
