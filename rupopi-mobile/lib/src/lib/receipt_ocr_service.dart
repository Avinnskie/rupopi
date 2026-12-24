import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

import '../data/receipt_scan_result.dart';
import 'price_screenshot_parser.dart';
import 'receipt_parser.dart';

class ReceiptOcrService {
  ReceiptOcrService({ImagePicker? imagePicker})
      : _imagePicker = imagePicker ?? ImagePicker();

  final ImagePicker _imagePicker;

  bool get isNativeMlKitSupported =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  Future<String?> pickImagePath(ImageSource source) async {
    final picked = await _imagePicker.pickImage(
      source: source,
      imageQuality: 90,
      maxWidth: 1800,
    );
    return picked?.path;
  }

  Future<ReceiptScanResult?> pickAndScan(ImageSource source) async {
    final path = await pickImagePath(source);
    if (path == null) return null;
    return scanImagePath(path);
  }

  Future<ReceiptScanResult> scanImagePath(String imagePath) async {
    if (!isNativeMlKitSupported) {
      throw UnsupportedError(
        'Google ML Kit OCR berjalan on-device di Android & iOS. Gunakan Mode Simulasi Struk untuk uji di desktop/emulator.',
      );
    }

    final inputImage = InputImage.fromFilePath(imagePath);
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);

    try {
      final recognized = await recognizer.processImage(inputImage);
      final orderedText = _reconstructOrderedLines(recognized);
      return ReceiptParser.parse(
        orderedText.isEmpty ? recognized.text : orderedText,
        imagePath: imagePath,
        isSimulated: false,
      );
    } finally {
      await recognizer.close();
    }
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
    return ReceiptParser.parse(
      template.rawText,
      isSimulated: true,
    );
  }

  /// Reconstructs receipt rows by sorting ML Kit text lines vertically and
  /// joining elements on the same horizontal row (crucial for thermal receipts
  /// where item name is on the left and price is aligned on the right).
  /// Also filters out steeply rotated diagonal background watermarks (such as
  /// "BCA" tiles across myBCA / BCA Mobile transfer proofs).
  String _reconstructOrderedLines(RecognizedText recognized) {
    final allLines = <TextLine>[];
    for (final block in recognized.blocks) {
      for (final line in block.lines) {
        if (!_isDiagonalBankWatermark(line)) {
          allLines.add(line);
        }
      }
    }
    if (allLines.isEmpty) return recognized.text;

    final skewAngle = _estimateDocumentSkewAngle(allLines);
    final cosA = math.cos(skewAngle);
    final sinA = math.sin(skewAngle);

    double deskewedCenterY(TextLine line) {
      final c = line.boundingBox.center;
      return c.dy * cosA - c.dx * sinA;
    }

    double deskewedLeftX(TextLine line) {
      final box = line.boundingBox;
      return box.left * cosA + box.center.dy * sinA;
    }

    double trueLineHeight(TextLine line) {
      final pts = line.cornerPoints;
      if (pts.length >= 4) {
        final dx = (pts[3].x - pts[0].x).toDouble();
        final dy = (pts[3].y - pts[0].y).toDouble();
        final h = math.sqrt(dx * dx + dy * dy);
        if (h > 0) return h;
      }
      return line.boundingBox.height;
    }

    allLines.sort((a, b) => deskewedCenterY(a).compareTo(deskewedCenterY(b)));

    final rows = <List<TextLine>>[];
    final rowAnchorY = <double>[];
    for (final line in allLines) {
      final lineY = deskewedCenterY(line);
      if (rows.isEmpty) {
        rows.add([line]);
        rowAnchorY.add(lineY);
        continue;
      }
      final currentRow = rows.last;
      final refHeight = trueLineHeight(currentRow.first);
      final rowTolerance = (refHeight * 0.65).clamp(8.0, 28.0);
      final centerDiff = (lineY - rowAnchorY.last).abs();

      if (centerDiff <= rowTolerance) {
        currentRow.add(line);
        final sumY = currentRow.fold<double>(
          0,
          (acc, item) => acc + deskewedCenterY(item),
        );
        rowAnchorY[rowAnchorY.length - 1] = sumY / currentRow.length;
      } else {
        rows.add([line]);
        rowAnchorY.add(lineY);
      }
    }

    final buffer = StringBuffer();
    for (final row in rows) {
      row.sort((a, b) => deskewedLeftX(a).compareTo(deskewedLeftX(b)));
      buffer.writeln(row.map((e) => e.text.trim()).join('  '));
    }
    return buffer.toString().trim();
  }

  /// Estimates slight paper tilt (<= 12 degrees) from wide horizontal text
  /// lines so left labels and right-aligned prices on slanted thermal receipts
  /// still group onto the same logical row.
  double _estimateDocumentSkewAngle(List<TextLine> lines) {
    final angles = <double>[];
    for (final line in lines) {
      final pts = line.cornerPoints;
      if (pts.length < 2) continue;
      final dx = (pts[1].x - pts[0].x).toDouble();
      final dy = (pts[1].y - pts[0].y).toDouble();
      if (dx <= 0) continue;
      final h = line.boundingBox.height;
      if (dx < 40 || (h > 0 && dx < h * 2.2)) continue;
      final angle = math.atan2(dy, dx);
      final angleDeg = (angle * 180.0 / math.pi).abs();
      if (angleDeg <= 12.0) {
        angles.add(angle);
      }
    }
    if (angles.length < 3) return 0.0;
    angles.sort();
    return angles[angles.length ~/ 2];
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
