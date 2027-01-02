import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

import 'balance_screenshot_parser.dart';
import 'price_screenshot_parser.dart' show ScreenshotLine;

/// Membaca saldo dari beberapa screenshot, seluruhnya di dalam HP.
///
/// Gambar dan teks aslinya tidak disimpan maupun dikirim. Yang keluar dari sini
/// hanya angka usulan dan nama dompetnya.
class BalanceScanService {
  BalanceScanService({ImagePicker? imagePicker})
    : _imagePicker = imagePicker ?? ImagePicker();

  static const maxImages = 10;

  final ImagePicker _imagePicker;

  static bool get isSupported =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  /// Kosong kalau tidak jadi memilih gambar.
  Future<List<BalanceReading>> pickAndRead() async {
    final picked = await _imagePicker.pickMultiImage(limit: maxImages);
    if (picked.isEmpty) return const [];
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      return [
        // `limit` hanya saran di sebagian versi Android.
        for (final image in picked.take(maxImages))
          await _read(recognizer, image.path),
      ];
    } finally {
      await recognizer.close();
      for (final image in picked) {
        await _discard(image.path);
      }
    }
  }

  static Future<BalanceReading> _read(
    TextRecognizer recognizer,
    String path,
  ) async {
    try {
      final recognized = await recognizer.processImage(
        InputImage.fromFilePath(path),
      );
      return BalanceScreenshotParser.parse([
        for (final block in recognized.blocks)
          for (final line in block.lines)
            ScreenshotLine(
              text: line.text,
              top: line.boundingBox.top,
              height: line.boundingBox.height,
            ),
      ]);
    } catch (error) {
      // Satu gambar yang rusak tidak menggagalkan gambar lainnya.
      if (kDebugMode) {
        debugPrint('Screenshot dilewati: ${error.runtimeType}');
      }
      return const BalanceReading();
    }
  }

  /// Pemilih gambar menaruh salinannya di folder sementara aplikasi. Hanya
  /// salinan itu yang dihapus, foto di galeri tidak disentuh.
  static Future<void> _discard(String path) async {
    final isCopy = path.contains('/cache/') || path.contains('/tmp/');
    if (!isCopy) return;
    try {
      await File(path).delete();
    } catch (_) {
      // Sistem akan membersihkannya sendiri.
    }
  }
}
