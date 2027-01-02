import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

import '../data/receipt_scan_result.dart';
import 'price_screenshot_parser.dart';
import 'receipt_header_reader.dart';
import 'receipt_image_enhancer.dart';
import 'receipt_layout.dart';
import 'receipt_parser.dart';
import 'receipt_text_reader.dart';
import 'receipt_total_finder.dart';

class ReceiptOcrService {
  ReceiptOcrService({ImagePicker? imagePicker})
    : _imagePicker = imagePicker ?? ImagePicker();

  final ImagePicker _imagePicker;

  bool get isNativeMlKitSupported =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  Future<String?> pickImagePath(ImageSource source) async {
    // Di browser fotonya dikecilkan saat dibaca, jadi tidak perlu dua kali.
    if (kIsWeb) return (await _imagePicker.pickImage(source: source))?.path;
    final picked = await _imagePicker.pickImage(
      source: source,
      imageQuality: 92,
      maxWidth: 3000,
      maxHeight: 4000,
    );
    return picked?.path;
  }

  /// Lebar gambar yang dicoba saat hasil baca pertama belum meyakinkan. Ukuran
  /// yang berbeda membuat huruf yang tadinya salah sering terbaca benar.
  static const _retryWidths = [1200, 800];

  /// Lebar kertas saat struk dibaca di browser. Pembacanya lebih teliti di
  /// ukuran kecil, jadi yang kecil dibaca lebih dulu.
  static const _browserWidths = [800, 1000, 1200];

  /// Membaca struk dari foto. Foto aslinya dibaca lebih dulu. Kalau totalnya
  /// belum terbukti, versi yang sudah dijernihkan ikut dibaca lalu semua
  /// hasilnya digabung.
  ///
  /// [known] adalah toko yang pernah dicatat, untuk membetulkan nama toko yang
  /// salah terbaca.
  Future<ReceiptScanResult> scanImagePath(
    String imagePath, {
    List<KnownMerchant> known = const [],
  }) async {
    if (kIsWeb) return _scanInBrowser(imagePath, known);
    if (!isNativeMlKitSupported) {
      throw UnsupportedError(
        'Google ML Kit OCR berjalan on-device di Android & iOS. Gunakan Mode Simulasi Struk untuk uji di desktop/emulator.',
      );
    }

    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    Directory? workspace;
    try {
      final readings = [await _read(recognizer, imagePath)];
      ReceiptScanResult combine() => ReceiptParser.parseReadings(
        readings,
        imagePath: imagePath,
        known: known,
      );

      var result = combine();
      // Nama toko yang belum dikenal layak dibaca sekali lagi.
      if (_isConvincing(result) &&
          (result.isAppScreen ||
              result.isTopUp ||
              result.isMerchantRecognized)) {
        return result;
      }

      try {
        workspace = await Directory.systemTemp.createTemp('rupopi_struk');
        final clearer = await ReceiptImageEnhancer.enhance(
          imagePath,
          widths: _retryWidths,
          directory: workspace,
        );
        for (final path in clearer) {
          readings.add(await _read(recognizer, path));
          result = combine();
          if (_isConvincing(result)) break;
        }
      } catch (error) {
        // Foto yang tidak bisa diolah tetap punya hasil baca pertamanya.
        if (kDebugMode) {
          debugPrint('Penjernihan struk dilewati: ${error.runtimeType}');
        }
      }
      return result;
    } finally {
      await recognizer.close();
      if (workspace != null) {
        await workspace.delete(recursive: true).catchError((_) => workspace!);
      }
    }
  }

  Future<ReceiptScanResult> _scanInBrowser(
    String url,
    List<KnownMerchant> known,
  ) async {
    final readings = <List<ReceiptRow>>[];
    ReceiptScanResult combine() =>
        ReceiptParser.parseReadings(readings, imagePath: url, known: known);

    for (final width in _browserWidths) {
      try {
        final pieces = await readReceiptInBrowser(url, width: width);
        readings.add(ReceiptLayout.rows(OcrPiece.decode(pieces)));
      } catch (error) {
        // Hasil baca yang sudah ada tetap dipakai.
        if (readings.isEmpty) rethrow;
        if (kDebugMode) {
          debugPrint('Pembacaan ulang struk dilewati: ${error.runtimeType}');
        }
        break;
      }
      if (_isConvincing(combine())) break;
    }
    return combine();
  }

  /// Totalnya terbukti oleh angka lain dan rincian barangnya ikut terbaca, atau
  /// ini bukti bayar dari aplikasi yang tulisannya memang sudah tajam.
  static bool _isConvincing(ReceiptScanResult result) =>
      result.totalAmount > 0 &&
      (result.isTopUp ||
          (result.totalCheck.isProven && result.items.isNotEmpty) ||
          (result.totalCheck == ReceiptTotalCheck.labelled &&
              result.isAppScreen));

  Future<List<ReceiptRow>> _read(
    TextRecognizer recognizer,
    String imagePath,
  ) async {
    final recognized = await recognizer.processImage(
      InputImage.fromFilePath(imagePath),
    );
    final rows = ReceiptLayout.rows([
      for (final block in recognized.blocks)
        for (final line in block.lines)
          if (!_isDiagonalBankWatermark(line))
            OcrPiece(line.text, _cornersOf(line)),
    ]);
    if (rows.isNotEmpty) return rows;
    return [
      for (final line in recognized.text.split('\n'))
        if (line.trim().isNotEmpty) ReceiptRow(text: line, height: 0),
    ];
  }

  static List<math.Point<double>> _cornersOf(TextLine line) {
    if (line.cornerPoints.length >= 4) {
      return [
        for (final p in line.cornerPoints.take(4))
          math.Point(p.x.toDouble(), p.y.toDouble()),
      ];
    }
    final box = line.boundingBox;
    return [
      math.Point(box.left, box.top),
      math.Point(box.right, box.top),
      math.Point(box.right, box.bottom),
      math.Point(box.left, box.bottom),
    ];
  }

  /// Membaca harga dari screenshot halaman produk atau keranjang, untuk
  /// "Coba Dulu". Hasilnya null kalau tidak ada harga yang terbaca.
  Future<ScreenshotPrice?> readPriceFromImage(String imagePath) async {
    if (!isNativeMlKitSupported) return null;
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final recognized = await recognizer.processImage(
        InputImage.fromFilePath(imagePath),
      );
      return PriceScreenshotParser.parse([
        for (final block in recognized.blocks)
          for (final line in block.lines)
            ScreenshotLine(
              text: line.text,
              top: line.boundingBox.top,
              height: line.boundingBox.height,
            ),
      ]);
    } finally {
      await recognizer.close();
    }
  }

  ReceiptScanResult scanDemoReceipt(DemoReceiptTemplate template) {
    return ReceiptParser.parse(template.rawText, isSimulated: true);
  }

  /// Detects tiled diagonal background watermarks (e.g. rotated "BCA" logos)
  /// using ML Kit cornerPoints orientation so they never merge into data rows.
  bool _isDiagonalBankWatermark(TextLine line) {
    final pts = line.cornerPoints;
    if (pts.length < 2) return false;
    final dx = (pts[1].x - pts[0].x).toDouble();
    final dy = (pts[1].y - pts[0].y).toDouble();
    if (dx == 0 && dy == 0) return false;
    final angleDeg = (math.atan2(dy, dx) * 180.0 / math.pi).abs();
    if (angleDeg < 14.0) return false;

    final clean = line.text.trim().toUpperCase();
    const watermarks = {
      'BCA',
      'MYBCA',
      'M-BCA',
      'BRI',
      'BRIMO',
      'BNI',
      'MANDIRI',
      'LIVIN',
      'BSI',
      'SEABANK',
      'JAGO',
      'DANA',
      'OVO',
      'GOPAY',
      'QRIS',
    };
    if (watermarks.contains(clean)) return true;
    // Also skip very short rotated single-token watermark artifacts (e.g. "BC", "CA")
    if (angleDeg >= 18.0 && RegExp(r'^[A-Z]{2,5}$').hasMatch(clean)) {
      return true;
    }
    return false;
  }
}
