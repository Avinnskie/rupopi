import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import 'receipt_bitmap.dart';

/// Menyiapkan versi foto struk yang lebih mudah dibaca: dipotong sampai batas
/// kertas, pencahayaannya diratakan, dan tinta pudarnya digelapkan.
class ReceiptImageEnhancer {
  ReceiptImageEnhancer._();

  /// Batas sisi panjang foto yang diolah, supaya memori HP tetap aman.
  static const _longestSide = 3200;

  /// Membuat satu berkas PNG sementara untuk tiap lebar di [widths]. Yang
  /// memanggil wajib menghapus [directory]-nya setelah selesai.
  static Future<List<String>> enhance(
    String path, {
    required List<int> widths,
    required Directory directory,
  }) async {
    final images = await enhanceBytes(
      await File(path).readAsBytes(),
      widths: widths,
    );
    final paths = <String>[];
    for (final (i, png) in images.indexed) {
      final file = File('${directory.path}/struk_$i.png');
      await file.writeAsBytes(png);
      paths.add(file.path);
    }
    return paths;
  }

  static Future<List<Uint8List>> enhanceBytes(
    Uint8List photo, {
    required List<int> widths,
  }) async {
    final source = await _decode(photo);
    final List<ReceiptBitmap> results;
    try {
      final pixels = await source.toByteData();
      if (pixels == null) return const [];
      results = await compute(_enhanceAll, (
        rgba: pixels.buffer.asUint8List(),
        width: source.width,
        height: source.height,
        widths: widths,
      ));
    } finally {
      source.dispose();
    }
    return [for (final bitmap in results) await _encode(bitmap)];
  }

  static Future<ui.Image> _decode(Uint8List bytes) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final codec = await ui.instantiateImageCodecWithSize(
      buffer,
      getTargetSize: (width, height) {
        final scale = _longestSide / math.max(width, height);
        return scale >= 1
            ? ui.TargetImageSize(width: width, height: height)
            : ui.TargetImageSize(
                width: (width * scale).round(),
                height: (height * scale).round(),
              );
      },
    );
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  }

  static Future<Uint8List> _encode(ReceiptBitmap bitmap) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bitmap.toRgba());
    final descriptor = ui.ImageDescriptor.raw(
      buffer,
      width: bitmap.width,
      height: bitmap.height,
      pixelFormat: ui.PixelFormat.rgba8888,
    );
    final codec = await descriptor.instantiateCodec();
    final image = (await codec.getNextFrame()).image;
    try {
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      return png!.buffer.asUint8List();
    } finally {
      image.dispose();
      codec.dispose();
      descriptor.dispose();
      buffer.dispose();
    }
  }
}

List<ReceiptBitmap> _enhanceAll(
  ({Uint8List rgba, int width, int height, List<int> widths}) job,
) {
  final photo = ReceiptBitmap.fromRgba(job.rgba, job.width, job.height);
  final paper = photo.croppedToPaper();
  return [for (final width in job.widths) paper.readable(width)];
}
