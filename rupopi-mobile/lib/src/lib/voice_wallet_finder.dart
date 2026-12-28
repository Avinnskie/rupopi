import '../data/wallet_model.dart';
import 'voice_lexicon.dart';
import 'voice_words.dart';

/// Dompet yang disebut di kalimat, beserta kata depannya.
class WalletMention {
  const WalletMention({
    required this.from,
    required this.to,
    required this.label,
    required this.preposition,
    this.wallet,
    this.type,
  });

  final int from;
  final int to;

  /// Nama yang diucapkan, misalnya "GoPay".
  final String label;
  final String preposition;

  /// Kosong kalau dompet itu belum ada di aplikasi.
  final WalletModel? wallet;
  final WalletType? type;

  bool get isPayment => WalletFinder.payWords.contains(preposition);
  bool get isSource => preposition == 'dari';
  bool get isTarget => preposition == 'ke' || preposition == 'masuk';
}

class WalletFinder {
  WalletFinder(this.wallets, {this.defaultWalletId});

  final List<WalletModel> wallets;
  final String? defaultWalletId;

  static const payWords = {
    'pakai', 'pake', 'pakek', 'lewat', 'via', 'dengan', 'melalui', //
    'menggunakan', 'scan', 'metode', 'bayar', 'dibayar', 'potong',
  };

  static const _prepositions = {
    ...payWords,
    'dari',
    'ke',
    'masuk',
    'di',
    'isi',
    'up',
    'saldo',
  };

  static const _holders = {
    'rekening', 'rek', 'dompet', 'saldo', 'kartu', 'bank', 'akun', //
    'aplikasi', 'uang',
  };

  static const Map<String, (String, WalletType)> _brands = {
    'gopay': ('GoPay', WalletType.ewallet),
    'ovo': ('OVO', WalletType.ewallet),
    'dana': ('DANA', WalletType.ewallet),
    'shopeepay': ('ShopeePay', WalletType.ewallet),
    'linkaja': ('LinkAja', WalletType.ewallet),
    'i.saku': ('i.saku', WalletType.ewallet),
    'isaku': ('i.saku', WalletType.ewallet),
    'astrapay': ('AstraPay', WalletType.ewallet),
    'bca': ('BCA', WalletType.bank),
    'mybca': ('BCA', WalletType.bank),
    'bri': ('BRI', WalletType.bank),
    'brimo': ('BRI', WalletType.bank),
    'bni': ('BNI', WalletType.bank),
    'bsi': ('BSI', WalletType.bank),
    'btn': ('BTN', WalletType.bank),
    'mandiri': ('Mandiri', WalletType.bank),
    'livin': ('Mandiri', WalletType.bank),
    'cimb': ('CIMB', WalletType.bank),
    'permata': ('Permata', WalletType.bank),
    'danamon': ('Danamon', WalletType.bank),
    'jago': ('Jago', WalletType.bank),
    'jenius': ('Jenius', WalletType.bank),
    'seabank': ('SeaBank', WalletType.bank),
    'blu': ('blu', WalletType.bank),
    'superbank': ('Superbank', WalletType.bank),
    'maybank': ('Maybank', WalletType.bank),
  };

  static const Map<String, WalletType> _kinds = {
    'tunai': WalletType.cash, 'cash': WalletType.cash, //
    'kontan': WalletType.cash, 'kes': WalletType.cash, //
    'e-wallet': WalletType.ewallet, 'ewallet': WalletType.ewallet, //
    'rekening': WalletType.bank, 'bank': WalletType.bank, //
    'atm': WalletType.bank, 'debit': WalletType.bank, //
    'm-banking': WalletType.bank, 'mbanking': WalletType.bank,
  };

  /// "Dana darurat" dan "dana sosial" bukan dompet DANA.
  static const _notTheWallet = {
    'darurat', 'sosial', 'pensiun', 'bantuan', 'kaget', 'desa', 'bos', //
    'talangan', 'usaha',
  };

  /// Nama bank yang juga kata biasa: "ayam jago", "usaha mandiri".
  static const _everydayBrands = {
    'dana',
    'jago',
    'mandiri',
    'permata',
    'jenius',
    'blu',
  };

  late final List<(WalletModel, List<String>, Set<String>)> _known = [
    for (final wallet in wallets)
      () {
        final name = [
          for (final w in VoiceWords.split(VoiceWords.repair(wallet.name)))
            w.key,
        ];
        return (
          wallet,
          name,
          {
            for (final key in name)
              if (_brands[key] != null) _brands[key]!.$1,
          },
        );
      }(),
  ];

  List<WalletMention> find(List<VoiceWord> words, {Set<int> skip = const {}}) {
    final mentions = <WalletMention>[];
    final keys = [for (final w in words) w.key];
    var i = 0;
    while (i < keys.length) {
      if (skip.contains(i)) {
        i++;
        continue;
      }
      final mention = _at(keys, i, skip);
      if (mention == null) {
        i++;
        continue;
      }
      mentions.add(mention);
      i = mention.to;
    }
    return mentions;
  }

  WalletMention? _at(List<String> keys, int i, Set<int> skip) {
    // Kata "dompet", "saldo", "rekening" di depan nama ikut terpakai.
    var before = i - 1;
    while (before >= 0 &&
        _holders.contains(keys[before]) &&
        !_prepositions.contains(keys[before])) {
      before--;
    }
    var preposition = before >= 0 && _prepositions.contains(keys[before])
        ? keys[before]
        : '';
    if (preposition == 'saldo' && before > 0) {
      final outer = keys[before - 1];
      if (_prepositions.contains(outer)) preposition = outer;
    }

    WalletMention mention(
      int to,
      String label,
      WalletModel? w,
      WalletType? t,
    ) => WalletMention(
      from: before + 1,
      to: to,
      label: label,
      preposition: preposition,
      wallet: w,
      type: t ?? w?.type,
    );

    // 1. Nama dompet milik pengguna, yang terpanjang lebih dulu.
    WalletModel? named;
    var namedLength = 0;
    for (final (wallet, name, _) in _known) {
      if (name.isEmpty || name.length <= namedLength) continue;
      if (i + name.length > keys.length) continue;
      var same = true;
      for (var j = 0; j < name.length && same; j++) {
        same = !skip.contains(i + j) && keys[i + j] == name[j];
      }
      if (!same) continue;
      final isPlain =
          name.length == 1 &&
          !_brands.containsKey(name.first) &&
          !_kinds.containsKey(name.first);
      if (isPlain &&
          preposition.isEmpty &&
          (VoiceLexicon.isEverydayWord(name.first) || i == 0)) {
        continue;
      }
      if (_isOtherMeaning(keys, i)) continue;
      named = wallet;
      namedLength = name.length;
    }
    if (named != null) return mention(i + namedLength, named.name, named, null);

    // 2. Merek dompet atau bank.
    final brand = _brands[keys[i]];
    if (brand != null && !_isOtherMeaning(keys, i)) {
      final (label, type) = brand;
      for (final (wallet, _, brands) in _known) {
        if (brands.contains(label)) return mention(i + 1, label, wallet, type);
      }
      for (final (wallet, _, brands) in _known) {
        if (wallet.type == type && brands.isEmpty) {
          return mention(i + 1, label, wallet, type);
        }
      }
      if (preposition.isEmpty && _everydayBrands.contains(keys[i])) {
        return null;
      }
      return mention(i + 1, label, null, type);
    }

    // 3. Jenis dompetnya saja: "tunai", "rekening", "e-wallet".
    if (keys[i] == 'qris') {
      final usual = _byId(defaultWalletId);
      final wallet = usual != null && usual.type != WalletType.cash
          ? usual
          : firstOf(WalletType.ewallet) ?? firstOf(WalletType.bank);
      return mention(i + 1, 'QRIS', wallet, wallet?.type);
    }
    final kind = _kinds[keys[i]];
    if (kind != null) {
      // "rekening BCA": biarkan nama di belakangnya yang menentukan.
      final next = i + 1 < keys.length ? keys[i + 1] : '';
      if (_holders.contains(keys[i]) && _brands.containsKey(next)) return null;
      final usual = _byId(defaultWalletId);
      final wallet = usual?.type == kind ? usual : firstOf(kind);
      return mention(i + 1, wallet?.name ?? keys[i], wallet, kind);
    }

    // 4. Nama yang salah dengar, hanya sesudah kata seperti "pakai".
    if (preposition.isEmpty || preposition == 'di' || preposition == 'bayar') {
      return null;
    }
    WalletModel? closest;
    var best = 0.76;
    var length = 0;
    for (final (wallet, name, _) in _known) {
      final joined = name.join();
      if (VoiceWords.sound(joined).length < 4) continue;
      for (var n = 1; n <= name.length + 1 && i + n <= keys.length; n++) {
        if (skip.contains(i + n - 1)) break;
        final alike = VoiceWords.alike(keys.sublist(i, i + n).join(), joined);
        if (alike > best) {
          best = alike;
          closest = wallet;
          length = n;
        }
      }
    }
    return closest == null
        ? null
        : mention(i + length, closest.name, closest, null);
  }

  bool _isOtherMeaning(List<String> keys, int i) =>
      keys[i] == 'dana' &&
      i + 1 < keys.length &&
      _notTheWallet.contains(keys[i + 1]);

  WalletModel? firstOf(WalletType type) {
    for (final w in wallets) {
      if (w.type == type) return w;
    }
    return null;
  }

  WalletModel? _byId(String? id) {
    for (final w in wallets) {
      if (w.id == id) return w;
    }
    return null;
  }

  WalletModel? get fallback =>
      _byId(defaultWalletId) ?? (wallets.isEmpty ? null : wallets.first);
}
