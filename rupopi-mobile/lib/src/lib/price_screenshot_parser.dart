/// Satu baris teks dari screenshot, dengan letak dan tingginya di gambar.
class ScreenshotLine {
  const ScreenshotLine({
    required this.text,
    required this.top,
    required this.height,
  });

  final String text;
  final double top;
  final double height;

  double get centerY => top + height / 2;
}

class ScreenshotPrice {
  const ScreenshotPrice({
    required this.price,
    this.title,
    this.isCartTotal = false,
  });

  final double price;
  final String? title;

  /// Benar kalau harganya diambil dari baris total keranjang atau pembayaran.
  final bool isCartTotal;
}

/// Membaca harga dari screenshot halaman produk atau keranjang belanja.
///
/// Keranjang: ambil angka di baris total. Halaman produk: ambil harga yang
/// hurufnya paling besar, karena harga coret, ongkir, dan voucher selalu
/// ditulis lebih kecil.
class PriceScreenshotParser {
  PriceScreenshotParser._();

  static final RegExp _amount = RegExp(
    r'(?:rp|idr)\s*\.?\s*(\d[\d.,]*)\s*(rb|ribu|k|jt|juta)?(?![a-z])',
    caseSensitive: false,
  );

  static const List<String> _totalLabels = [
    'total pembayaran',
    'total bayar',
    'total tagihan',
    'total pesanan',
    'total belanja',
    'total harga',
    'subtotal',
    'total',
  ];

  /// Baris yang angkanya bukan harga barang.
  static final RegExp _notItemPrice = RegExp(
    r'ongkir|ongkos|voucher|diskon|hemat|cashback|koin|cicil|/\s*bln|per bulan|'
    r'min\.|minimal|gratis|potongan|biaya|asuransi|proteksi|saldo|poin',
    caseSensitive: false,
  );

  static final RegExp _interfaceText = RegExp(
    r'\b(?:keranjang|beli sekarang|checkout|terjual|rating|penilaian|ulasan|'
    r'chat|toko|star|mall|pilih|varian|stok|pengiriman|dikirim|garansi|'
    r'lihat|semua|cari di)\b|\d+%',
    caseSensitive: false,
  );

  static ScreenshotPrice? parse(List<ScreenshotLine> lines) {
    if (lines.isEmpty) return null;
    final sorted = [...lines]..sort((a, b) => a.centerY.compareTo(b.centerY));

    final total = _findTotal(sorted);
    if (total != null) {
      return ScreenshotPrice(price: total, isCartTotal: true);
    }

    ScreenshotLine? best;
    double bestPrice = 0;
    for (final line in sorted) {
      if (_notItemPrice.hasMatch(line.text)) continue;
      final price = _priceIn(line.text);
      if (price == null) continue;
      // Harus jelas lebih besar untuk menggeser harga yang letaknya di atas.
      if (best == null || line.height > best.height * 1.12) {
        best = line;
        bestPrice = price;
      }
    }
    if (best == null) return null;
    return ScreenshotPrice(price: bestPrice, title: _titleNear(sorted, best));
  }

  static double? _findTotal(List<ScreenshotLine> lines) {
    for (final label in _totalLabels) {
      for (final line in lines) {
        final text = line.text.toLowerCase();
        if (!text.contains(label)) continue;
        if (label == 'total' && !RegExp(r'(^|\s)total\b').hasMatch(text)) {
          continue;
        }
        if (_notItemPrice.hasMatch(text)) continue;
        final own = _priceIn(line.text);
        if (own != null) return own;

        // Label di kiri dan angka di kanan terbaca sebagai dua baris terpisah.
        ScreenshotLine? partner;
        for (final other in lines) {
          if (identical(other, line)) continue;
          final gap = other.centerY - line.centerY;
          final reach = line.height > other.height ? line.height : other.height;
          if (gap < -reach * 0.8 || gap > reach * 2.2) continue;
          if (_notItemPrice.hasMatch(other.text)) continue;
          if (_priceIn(other.text) == null) continue;
          if (partner == null ||
              (gap.abs() < (partner.centerY - line.centerY).abs())) {
            partner = other;
          }
        }
        if (partner != null) return _priceIn(partner.text);
      }
    }
    return null;
  }

  static double? _priceIn(String text) {
    final values = <double>[];
    for (final match in _amount.allMatches(text)) {
      final value = _toNumber(match.group(1)!, match.group(2));
      if (value >= 500) values.add(value);
    }
    if (values.isEmpty) return null;
    values.sort();
    // "Rp50.000 - Rp120.000" adalah rentang varian: pakai yang tertinggi.
    // "Rp129.000 Rp250.000" adalah harga promo dan harga coret: yang terendah.
    final isRange = RegExp(
      r'\d\s*[-–]\s*(?:rp|idr)',
      caseSensitive: false,
    ).hasMatch(text);
    return isRange ? values.last : values.first;
  }

  static double _toNumber(String digits, String? unit) {
    final suffix = unit?.toLowerCase();
    final multiplier = switch (suffix) {
      'rb' || 'ribu' || 'k' => 1000.0,
      'jt' || 'juta' => 1000000.0,
      _ => 1.0,
    };
    if (multiplier > 1) {
      final decimal = digits.replaceAll(',', '.');
      return ((double.tryParse(decimal) ?? 0) * multiplier).roundToDouble();
    }
    // Buang sen: "150.000,00" atau "150,000.00".
    final whole = digits.replaceFirst(RegExp(r'[.,]\d{2}$'), '');
    return double.tryParse(whole.replaceAll(RegExp(r'[.,]'), '')) ?? 0;
  }

  static String? _titleNear(
    List<ScreenshotLine> lines,
    ScreenshotLine priceLine,
  ) {
    bool looksLikeTitle(ScreenshotLine line) {
      final text = line.text.trim();
      return text.length >= 8 &&
          text.contains(' ') &&
          RegExp(r'[A-Za-z]{3}').hasMatch(text) &&
          _priceIn(text) == null &&
          !_interfaceText.hasMatch(text) &&
          !_notItemPrice.hasMatch(text);
    }

    final below = lines
        .where((l) => l.centerY > priceLine.centerY && looksLikeTitle(l))
        .toList();
    final above = lines
        .where((l) => l.centerY < priceLine.centerY && looksLikeTitle(l))
        .toList();
    final line = below.isNotEmpty
        ? below.first
        : (above.isNotEmpty ? above.last : null);
    if (line == null) return null;

    final words = line.text.trim().split(RegExp(r'\s+'));
    final buffer = StringBuffer();
    for (final word in words) {
      if (buffer.length + word.length + 1 > 32) break;
      if (buffer.isNotEmpty) buffer.write(' ');
      buffer.write(word);
    }
    final title = buffer.toString();
    return title.isEmpty ? null : title;
  }
}
