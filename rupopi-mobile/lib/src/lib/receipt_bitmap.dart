import 'dart:math' as math;
import 'dart:typed_data';

/// Gambar abu-abu 8 bit beserta pengolahan yang dibutuhkan untuk membaca struk.
class ReceiptBitmap {
  ReceiptBitmap(this.pixels, this.width, this.height)
    : assert(pixels.length == width * height);

  factory ReceiptBitmap.fromRgba(Uint8List rgba, int width, int height) {
    final pixels = Uint8List(width * height);
    for (var i = 0, p = 0; i < pixels.length; i++, p += 4) {
      pixels[i] = (rgba[p] * 77 + rgba[p + 1] * 150 + rgba[p + 2] * 29) >> 8;
    }
    return ReceiptBitmap(pixels, width, height);
  }

  final Uint8List pixels;
  final int width;
  final int height;

  Uint8List toRgba() {
    final rgba = Uint8List(pixels.length * 4);
    for (var i = 0, p = 0; i < pixels.length; i++, p += 4) {
      final value = pixels[i];
      rgba[p] = value;
      rgba[p + 1] = value;
      rgba[p + 2] = value;
      rgba[p + 3] = 255;
    }
    return rgba;
  }

  /// Dipotong sampai batas kertas. Kalau kertasnya tidak jelas batasnya,
  /// gambarnya dikembalikan utuh.
  ReceiptBitmap croppedToPaper() {
    final box = paperBounds();
    if (box == null) return this;
    final result = Uint8List(box.width * box.height);
    for (var y = 0; y < box.height; y++) {
      final from = (box.top + y) * width + box.left;
      result.setRange(y * box.width, (y + 1) * box.width, pixels, from);
    }
    return ReceiptBitmap(result, box.width, box.height);
  }

  /// Bidang terang terbesar di foto.
  math.Rectangle<int>? paperBounds() {
    final scale = 200 / math.max(width, height);
    if (scale >= 1) return null;
    final small = resized(
      math.max(1, (width * scale).round()),
      math.max(1, (height * scale).round()),
    );
    final w = small.width;
    final h = small.height;
    final blurred = _blur(_toFloat(small.pixels), w, h, 1);

    final threshold = _otsu(blurred);
    var brightCount = 0;
    var brightSum = 0.0;
    var darkSum = 0.0;
    for (final value in blurred) {
      if (value > threshold) {
        brightCount++;
        brightSum += value;
      } else {
        darkSum += value;
      }
    }
    final darkCount = blurred.length - brightCount;
    if (brightCount == 0 || darkCount == 0) return null;
    // Tangkapan layar dan foto yang seluruhnya kertas tidak perlu dipotong.
    if (brightCount > blurred.length * 0.93) return null;
    if (brightSum / brightCount - darkSum / darkCount < 38) return null;

    final largest = _largestRegion(blurred, threshold, w, h);
    final area = largest.where((inside) => inside == 1).length;
    if (area < blurred.length * 0.06) return null;

    final columns = Float64List(w);
    final rows = Float64List(h);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        if (largest[y * w + x] == 1) {
          columns[x]++;
          rows[y]++;
        }
      }
    }
    final (x0, x1) = _solidRange(columns, w);
    final (y0, y1) = _solidRange(rows, h);
    if ((x1 - x0) * (y1 - y0) > blurred.length * 0.93) return null;
    final left = (x0 / scale).floor().clamp(0, width - 1);
    final top = (y0 / scale).floor().clamp(0, height - 1);
    return math.Rectangle(
      left,
      top,
      math.min(width, (x1 / scale).ceil()) - left,
      math.min(height, (y1 / scale).ceil()) - top,
    );
  }

  /// Rentang yang cukup terisi, ditambah sedikit jarak supaya huruf di tepi
  /// kertas tidak ikut terpotong.
  static (int, int) _solidRange(Float64List counts, int length) {
    final limit = counts.reduce(math.max) * 0.18;
    final first = counts.indexWhere((c) => c > limit);
    final last = counts.lastIndexWhere((c) => c > limit);
    return (math.max(0, first - 2), math.min(length, last + 3));
  }

  static Uint8List _largestRegion(
    Float32List values,
    double threshold,
    int w,
    int h,
  ) {
    final labels = Int32List(values.length);
    final stack = <int>[];
    var next = 0;
    var bestLabel = 0;
    var bestSize = 0;
    for (var start = 0; start < values.length; start++) {
      if (labels[start] != 0 || values[start] <= threshold) continue;
      next++;
      var size = 0;
      labels[start] = next;
      stack.add(start);
      while (stack.isNotEmpty) {
        final at = stack.removeLast();
        size++;
        final x = at % w;
        void visit(int to) {
          if (labels[to] == 0 && values[to] > threshold) {
            labels[to] = next;
            stack.add(to);
          }
        }

        if (x > 0) visit(at - 1);
        if (x < w - 1) visit(at + 1);
        if (at >= w) visit(at - w);
        if (at < w * (h - 1)) visit(at + w);
      }
      if (size > bestSize) {
        bestSize = size;
        bestLabel = next;
      }
    }
    return Uint8List.fromList([
      for (final label in labels) label == bestLabel && label != 0 ? 1 : 0,
    ]);
  }

  static double _otsu(Float32List values) {
    final histogram = Int32List(256);
    for (final value in values) {
      histogram[value.round().clamp(0, 255)]++;
    }
    var total = 0.0;
    for (var i = 0; i < 256; i++) {
      total += i * histogram[i];
    }
    var best = 0.0;
    var threshold = 0;
    var count = 0;
    var sum = 0.0;
    for (var i = 0; i < 256; i++) {
      count += histogram[i];
      sum += i * histogram[i];
      final rest = values.length - count;
      if (count == 0 || rest == 0) continue;
      final gap = sum / count - (total - sum) / rest;
      final spread = gap * gap * count * rest;
      if (spread > best) {
        best = spread;
        threshold = i;
      }
    }
    return threshold.toDouble();
  }

  /// Bagian kertas yang biasanya tertutup tinta paling pekat.
  static const _inkShare = 0.02;

  /// Versi dengan lebar [targetWidth] yang cahayanya rata dan tintanya jelas.
  /// Hurufnya tetap bergradasi; hitam putih mutlak justru merusak hasil baca.
  ReceiptBitmap readable(int targetWidth) {
    final scale = (targetWidth / width).clamp(0.2, 3.0);
    final sized = (scale - 1).abs() < 0.06
        ? this
        : resized((width * scale).round(), (height * scale).round());
    final w = sized.width;
    final h = sized.height;
    final smooth = _blur(_toFloat(sized.pixels), w, h, 1);

    // Warna kertas di sekitar tiap titik, dihitung tanpa piksel tintanya.
    final radius = math.max(8, w ~/ 18);
    final around = _blur(smooth, w, h, radius);
    final paperOnly = Float32List(smooth.length);
    final isPaper = Float32List(smooth.length);
    for (var i = 0; i < smooth.length; i++) {
      if (smooth[i] >= around[i] * 0.985) {
        paperOnly[i] = smooth[i];
        isPaper[i] = 1;
      }
    }
    final paperSum = _blur(paperOnly, w, h, radius);
    final paperShare = _blur(isPaper, w, h, radius);

    final ratio = Float32List(smooth.length);
    var brightest = 0.0;
    for (var i = 0; i < smooth.length; i++) {
      final paper = math.max(1.0, paperSum[i] / math.max(paperShare[i], 0.001));
      ratio[i] = math.min(1.0, smooth[i] / paper);
      brightest = math.max(brightest, around[i]);
    }

    // Sepekat apa tintanya. Meja yang gelap di sekeliling kertas tidak ikut
    // dihitung, karena membuat tinta pudar dikira sudah cukup gelap.
    const steps = 1024;
    final histogram = Int32List(steps + 1);
    var counted = 0;
    for (var y = h ~/ 12; y < h - h ~/ 12; y++) {
      for (var x = w ~/ 12; x < w - w ~/ 12; x++) {
        final i = y * w + x;
        if (around[i] < brightest * 0.6) continue;
        histogram[(ratio[i] * steps).round()]++;
        counted++;
      }
    }
    var seen = 0;
    var darkest = 0;
    final cutoff = counted * _inkShare;
    while (darkest < steps && (seen += histogram[darkest]) < cutoff) {
      darkest++;
    }
    final low = math.min(darkest / steps, 0.9);

    final result = Uint8List(smooth.length);
    for (var i = 0; i < result.length; i++) {
      result[i] = (255 * (ratio[i] - low) / (1 - low)).round().clamp(0, 255);
    }
    return ReceiptBitmap(result, w, h);
  }

  ReceiptBitmap resized(int newWidth, int newHeight) {
    final result = Uint8List(newWidth * newHeight);
    final stepX = width / newWidth;
    final stepY = height / newHeight;
    if (stepX > 1 && stepY > 1) {
      // Mengecilkan dengan rata-rata bidang supaya garis tipis tidak hilang.
      for (var y = 0; y < newHeight; y++) {
        final y0 = (y * stepY).floor();
        final y1 = math.max(y0 + 1, math.min(height, ((y + 1) * stepY).ceil()));
        for (var x = 0; x < newWidth; x++) {
          final x0 = (x * stepX).floor();
          final x1 = math.max(
            x0 + 1,
            math.min(width, ((x + 1) * stepX).ceil()),
          );
          var sum = 0;
          for (var sy = y0; sy < y1; sy++) {
            final row = sy * width;
            for (var sx = x0; sx < x1; sx++) {
              sum += pixels[row + sx];
            }
          }
          result[y * newWidth + x] = sum ~/ ((y1 - y0) * (x1 - x0));
        }
      }
      return ReceiptBitmap(result, newWidth, newHeight);
    }
    for (var y = 0; y < newHeight; y++) {
      final sy = ((y + 0.5) * stepY - 0.5).clamp(0.0, height - 1.0);
      final y0 = sy.floor();
      final y1 = math.min(y0 + 1, height - 1);
      final fy = sy - y0;
      for (var x = 0; x < newWidth; x++) {
        final sx = ((x + 0.5) * stepX - 0.5).clamp(0.0, width - 1.0);
        final x0 = sx.floor();
        final x1 = math.min(x0 + 1, width - 1);
        final fx = sx - x0;
        final top =
            pixels[y0 * width + x0] * (1 - fx) + pixels[y0 * width + x1] * fx;
        final bottom =
            pixels[y1 * width + x0] * (1 - fx) + pixels[y1 * width + x1] * fx;
        result[y * newWidth + x] = (top * (1 - fy) + bottom * fy).round();
      }
    }
    return ReceiptBitmap(result, newWidth, newHeight);
  }

  static Float32List _toFloat(Uint8List values) {
    final result = Float32List(values.length);
    for (var i = 0; i < values.length; i++) {
      result[i] = values[i].toDouble();
    }
    return result;
  }

  /// Rata-rata kotak, mendatar lalu menegak. Lamanya tidak bergantung [radius].
  static Float32List _blur(Float32List values, int w, int h, int radius) {
    final size = radius * 2 + 1;
    final across = Float32List(values.length);
    for (var y = 0; y < h; y++) {
      final row = y * w;
      var sum = 0.0;
      for (var x = -radius; x <= radius; x++) {
        sum += values[row + x.clamp(0, w - 1)];
      }
      for (var x = 0; x < w; x++) {
        across[row + x] = sum / size;
        sum += values[row + math.min(x + radius + 1, w - 1)];
        sum -= values[row + math.max(x - radius, 0)];
      }
    }
    final result = Float32List(values.length);
    final sums = Float64List(w);
    for (var y = -radius; y <= radius; y++) {
      final row = y.clamp(0, h - 1) * w;
      for (var x = 0; x < w; x++) {
        sums[x] += across[row + x];
      }
    }
    for (var y = 0; y < h; y++) {
      final row = y * w;
      final incoming = math.min(y + radius + 1, h - 1) * w;
      final outgoing = math.max(y - radius, 0) * w;
      for (var x = 0; x < w; x++) {
        result[row + x] = sums[x] / size;
        sums[x] += across[incoming + x] - across[outgoing + x];
      }
    }
    return result;
  }
}
