import '../data/wallet_preset.dart';
import 'price_screenshot_parser.dart' show ScreenshotLine;

/// Hasil membaca saldo dari satu screenshot. Tidak memuat teks aslinya.
class BalanceReading {
  const BalanceReading({
    this.candidates = const [],
    this.isSure = false,
    this.isHidden = false,
    this.preset,
  });

  /// Angka yang mungkin saldo, yang paling meyakinkan lebih dulu.
  final List<double> candidates;

  /// Angka pertama tertulis di dekat kata "saldo", dan tidak ada saingannya.
  final bool isSure;

  /// Saldonya sedang disembunyikan di aplikasinya, misalnya "Rp ••••••".
  final bool isHidden;

  /// Dompet yang namanya terbaca di layar. Null kalau tidak ada, atau ada
  /// lebih dari satu yang sama kuatnya.
  final WalletPreset? preset;
}

/// Mencari saldo di screenshot aplikasi bank atau e-wallet.
///
/// Hasilnya selalu hanya usulan. Pemiliknya yang memastikan angkanya.
class BalanceScreenshotParser {
  BalanceScreenshotParser._();

  static const _maxCandidates = 4;

  static final _amount = RegExp(
    r'(?:rp|idr)\s*[.:]?\s*(\d{1,3}(?:[.,\s]\d{3})+|\d+)([.,]\d{2})?(?!\d)',
    caseSensitive: false,
  );

  /// Tanpa "Rp" hanya diterima kalau ada pemisah ribuannya, supaya jam, nomor
  /// rekening, dan nomor HP tidak ikut terbaca.
  static final _bareAmount = RegExp(
    r'(?<![\d.,-])(\d{1,3}(?:[.,]\d{3})+)([.,]\d{2})?(?![\d.,]*\d)',
  );

  static final _balanceLabel = RegExp(
    r'\b(?:total\s+saldo|saldo|balance|total\s+uang|total\s+aset|uangmu)\b',
    caseSensitive: false,
  );

  /// Label yang memuat kata saldo tetapi bukan isi dompetnya.
  static final _notBalanceLabel = RegExp(
    r'minimum|minimal|mengendap|isi\s+saldo|top\s?up|tambah\s+saldo|promo|'
    r'cashback|bonus|limit|pinjam|paylater|cicil|koin|coin|poin|point',
    caseSensitive: false,
  );

  /// Baris yang angkanya hampir pasti bukan saldo.
  static final _otherAmount = RegExp(
    r'transfer|bayar|pembayaran|belanja|pengeluaran|pemasukan|masuk|keluar|'
    r'tagihan|promo|diskon|voucher|hemat|cashback|bonus|limit|pinjam|'
    r'paylater|cicil|koin|coin|poin|point|biaya|admin|minimal|minimum|'
    r'mengendap|gratis|s/d|hingga|top\s?up',
    caseSensitive: false,
  );

  static final _hidden = RegExp(
    // Titik-titik penutup saldo kadang terbaca sebagai deretan nol.
    r'(?:rp|idr)?\s*[•●∙·*xX.0oO]{4,}\s*$|saldo\s+disembunyikan',
    caseSensitive: false,
  );

  static final _signs = RegExp(r'[-+−–]\s*(?:rp|idr)', caseSensitive: false);

  static BalanceReading parse(List<ScreenshotLine> lines) {
    if (lines.isEmpty) return const BalanceReading();
    final sorted = [...lines]..sort((a, b) => a.centerY.compareTo(b.centerY));
    final labels = [
      for (final line in sorted)
        if (_balanceLabel.hasMatch(line.text) &&
            !_notBalanceLabel.hasMatch(line.text))
          line,
    ];

    final scored = <double, double>{};
    for (final line in sorted) {
      final amount = _amountIn(line.text);
      if (amount == null) continue;
      final score = _score(line, sorted, labels);
      if (score <= 0) continue;
      final known = scored[amount];
      if (known == null || score > known) scored[amount] = score;
    }
    final ranked = scored.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final isSure =
        ranked.isNotEmpty &&
        ranked.first.value >= _nearLabel &&
        (ranked.length == 1 || ranked.first.value - ranked[1].value >= 1);
    return BalanceReading(
      candidates: [for (final e in ranked.take(_maxCandidates)) e.key],
      isSure: isSure,
      isHidden: !isSure && _looksHidden(sorted, labels),
      preset: _presetOf(sorted),
    );
  }

  static const _nearLabel = 3.0;

  static double _score(
    ScreenshotLine line,
    List<ScreenshotLine> all,
    List<ScreenshotLine> labels,
  ) {
    var score = 1.0;
    final isLabelled = labels.any((label) => _isPair(label, line));
    if (isLabelled) score += 2;
    if (!isLabelled && _otherAmount.hasMatch(line.text)) return 0;
    if (_signs.hasMatch(line.text)) return 0;

    // Angka di baris yang sama dengan "Transfer" atau "Bayar" biasanya riwayat.
    final neighbour = all.any(
      (other) =>
          !identical(other, line) &&
          (other.centerY - line.centerY).abs() < line.height * 0.6 &&
          _otherAmount.hasMatch(other.text),
    );
    if (neighbour && !isLabelled) return 0;

    // Saldo utama hampir selalu ditulis paling besar di antara angka lain.
    final tallest = all
        .where((other) => _amountIn(other.text) != null)
        .map((other) => other.height)
        .fold(0.0, (a, b) => a > b ? a : b);
    if (tallest > 0) score += line.height / tallest;
    return score;
  }

  /// Angka di baris label itu sendiri, di kanannya, atau tepat di bawahnya.
  static bool _isPair(ScreenshotLine label, ScreenshotLine amount) {
    if (identical(label, amount)) return true;
    final gap = amount.centerY - label.centerY;
    final reach = label.height > amount.height ? label.height : amount.height;
    return gap > -reach * 0.8 && gap < reach * 2.4;
  }

  /// "Rp 0" sering terbaca "Rp O".
  static final _letterZero = RegExp(
    r'\b(rp|idr)\s*[.:]?\s*o\b',
    caseSensitive: false,
  );

  static double? _amountIn(String raw) {
    final text = raw.replaceAll(_letterZero, 'Rp 0');
    final match = _amount.firstMatch(text) ?? _bareAmount.firstMatch(text);
    if (match == null) return null;
    final digits = match.group(1)!.replaceAll(RegExp(r'\D'), '');
    // Lebih dari sebelas digit tidak masuk akal untuk saldo pribadi, tetapi
    // cocok untuk nomor rekening atau kartu.
    if (digits.isEmpty || digits.length > 11) return null;
    // "Rp 0000" adalah titik-titik penutup saldo yang salah terbaca.
    if (digits.length > 1 && digits.startsWith('0')) return null;
    return double.parse(digits);
  }

  static bool _looksHidden(
    List<ScreenshotLine> lines,
    List<ScreenshotLine> labels,
  ) => lines.any(
    (line) =>
        _hidden.hasMatch(line.text) &&
        labels.any((label) => _isPair(label, line)),
  );

  // --------------------------------------------------------- Nama dompet

  static final _names = <WalletPreset, RegExp>{
    WalletPreset.bca: RegExp(r'\b(?:my|klik|m-?)?bca\b', caseSensitive: false),
    WalletPreset.bri: RegExp(r'\bbri(?:mo)?\b', caseSensitive: false),
    WalletPreset.bni: RegExp(r'\b(?:bni|wondr)\b', caseSensitive: false),
    WalletPreset.mandiri: RegExp(
      r"\b(?:mandiri|livin'?)\b",
      caseSensitive: false,
    ),
    WalletPreset.seabank: RegExp(r'\bsea\s?bank\b', caseSensitive: false),
    WalletPreset.jago: RegExp(r'\bjago\b', caseSensitive: false),
    WalletPreset.gopay: RegExp(r'\bgo-?pay\b', caseSensitive: false),
    WalletPreset.dana: RegExp(r'\bDANA\b'),
    WalletPreset.ovo: RegExp(r'\bovo\b', caseSensitive: false),
    WalletPreset.shopeepay: RegExp(r'\bshopee\s?pay\b', caseSensitive: false),
  };

  static WalletPreset? _presetOf(List<ScreenshotLine> lines) {
    final counts = <WalletPreset, int>{};
    for (final line in lines) {
      // "Transfer ke BCA" menyebut bank lain, bukan pemilik layarnya.
      if (_otherAmount.hasMatch(line.text)) continue;
      for (final MapEntry(key: preset, value: name) in _names.entries) {
        if (name.hasMatch(line.text)) {
          counts[preset] = (counts[preset] ?? 0) + 1;
        }
      }
    }
    if (counts.isEmpty) return null;
    final ranked = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    if (ranked.length > 1 && ranked[0].value == ranked[1].value) return null;
    return ranked.first.key;
  }
}
