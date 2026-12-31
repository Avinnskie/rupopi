import 'dart:convert';
import 'dart:math' as math;

/// Satu potongan teks hasil OCR beserta keempat sudutnya, searah jarum jam dari
/// kiri atas.
class OcrPiece {
  const OcrPiece(this.text, this.corners);

  /// Hasil baca di browser, lihat `web/ocr/receipt_ocr.js`.
  static List<OcrPiece> decode(String json) => [
    for (final piece in (jsonDecode(json) as List).cast<Map<String, dynamic>>())
      OcrPiece(piece['text'] as String, [
        for (final corner in (piece['corners'] as List).cast<List<dynamic>>())
          math.Point(
            (corner[0] as num).toDouble(),
            (corner[1] as num).toDouble(),
          ),
      ]),
  ];

  final String text;
  final List<math.Point<double>> corners;

  double get _left => corners.map((p) => p.x).reduce(math.min);
  double get _right => corners.map((p) => p.x).reduce(math.max);
  double get _top => corners.map((p) => p.y).reduce(math.min);
  double get _bottom => corners.map((p) => p.y).reduce(math.max);

  double get angle =>
      math.atan2(corners[1].y - corners[0].y, corners[1].x - corners[0].x);

  double get width => corners[0].distanceTo(corners[1]);

  double get height {
    final side = corners[0].distanceTo(corners[3]);
    return side > 0 ? side : _bottom - _top;
  }

  math.Point<double> get center =>
      math.Point((_left + _right) / 2, (_top + _bottom) / 2);
}

/// Satu baris struk: label di kiri dan angka di kanan sudah menyatu.
class ReceiptRow {
  const ReceiptRow({required this.text, required this.height});

  /// Kolom dipisahkan dua spasi.
  final String text;

  /// Tinggi hurufnya. Nama toko biasanya dicetak lebih besar.
  final double height;
}

/// Menyusun potongan OCR menjadi baris seperti yang tercetak.
class ReceiptLayout {
  ReceiptLayout._();

  static const _maxTilt = 12 * math.pi / 180;

  static List<ReceiptRow> rows(List<OcrPiece> pieces) {
    final usable = pieces.where((p) => p.text.trim().isNotEmpty).toList();
    if (usable.isEmpty) return const [];

    final tilt = _tilt(usable);
    final placed = [for (final p in usable) _Placed(p, tilt)]
      ..sort((a, b) => a.y.compareTo(b.y));

    final rows = <List<_Placed>>[];
    for (final piece in placed) {
      List<_Placed>? best;
      var bestGap = double.infinity;
      // Kertas yang melengkung membuat beberapa baris berdekatan, jadi yang
      // dibandingkan bukan hanya baris terakhir.
      for (final row in rows.reversed.take(4)) {
        if (row.any((other) => other.overlaps(piece))) continue;
        final nearest = row.reduce(
          (a, b) => a.gapTo(piece) <= b.gapTo(piece) ? a : b,
        );
        final gap = (nearest.y - piece.y).abs();
        final limit = 0.55 * math.min(nearest.height, piece.height);
        if (gap <= limit && gap < bestGap) {
          best = row;
          bestGap = gap;
        }
      }
      if (best == null) {
        rows.add([piece]);
      } else {
        best.add(piece);
      }
    }

    rows.sort((a, b) => _middle(a).compareTo(_middle(b)));
    return [
      for (final row in rows)
        ReceiptRow(
          text: (row..sort((a, b) => a.left.compareTo(b.left)))
              .map((p) => p.text)
              .join('  '),
          height: row.map((p) => p.height).reduce(math.max),
        ),
    ];
  }

  static double _middle(List<_Placed> row) =>
      row.fold(0.0, (sum, p) => sum + p.y) / row.length;

  /// Kemiringan kertas. Dimulai dari sudut teks yang panjang, lalu dicari sudut
  /// di sekitarnya yang paling banyak menyejajarkan label dengan angkanya.
  static double _tilt(List<OcrPiece> pieces) {
    final angles = [
      for (final p in pieces)
        if (p.width > p.height * 2.2 && p.angle.abs() <= _maxTilt) p.angle,
    ]..sort();
    final start = angles.length < 3 ? 0.0 : angles[angles.length ~/ 2];
    if (pieces.length < 6) return start;

    var best = start;
    var bestScore = _alignment(pieces, start) * 1.03;
    for (var step = -10; step <= 10; step++) {
      if (step == 0) continue;
      final angle = start + step * 0.25 * math.pi / 180;
      final score = _alignment(pieces, angle);
      if (score > bestScore) {
        best = angle;
        bestScore = score;
      }
    }
    return best;
  }

  static double _alignment(List<OcrPiece> pieces, double angle) {
    final placed = [for (final p in pieces) _Placed(p, angle)];
    var score = 0.0;
    for (var i = 0; i < placed.length; i++) {
      for (var j = i + 1; j < placed.length; j++) {
        final a = placed[i];
        final b = placed[j];
        final reach = 0.3 * math.min(a.height, b.height);
        final gap = (a.y - b.y).abs();
        if (reach <= 0 || gap > reach * 3 || a.overlaps(b)) continue;
        score += math.exp(-(gap * gap) / (reach * reach));
      }
    }
    return score;
  }
}

class _Placed {
  _Placed(OcrPiece piece, double tilt)
    : text = piece.text.trim(),
      height = piece.height,
      y = piece.center.y * math.cos(tilt) - piece.center.x * math.sin(tilt),
      _x = piece.center.x * math.cos(tilt) + piece.center.y * math.sin(tilt),
      _half = math.max(piece.width, 1) / 2;

  final String text;
  final double height;
  final double y;
  final double _x;
  final double _half;

  double get left => _x - _half;
  double get right => _x + _half;

  double gapTo(_Placed other) => left > other.left
      ? math.max(0, left - other.right)
      : math.max(0, other.left - right);

  bool overlaps(_Placed other) {
    final shared = math.min(right, other.right) - math.max(left, other.left);
    return shared > 0.35 * 2 * math.min(_half, other._half);
  }
}
