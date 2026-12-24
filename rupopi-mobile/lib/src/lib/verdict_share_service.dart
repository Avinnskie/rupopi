import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Mengubah kartu putusan menjadi PNG dan membuka lembar bagikan bawaan HP.
class VerdictShareService {
  VerdictShareService._();

  /// 360 x 450 titik dikali 3 menjadi 1080 x 1350 piksel.
  static const double _pixelRatio = 3;

  static Future<List<int>> renderPng(RenderRepaintBoundary boundary) async {
    final image = await boundary.toImage(pixelRatio: _pixelRatio);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  static Future<void> share({
    required RenderRepaintBoundary boundary,
    required String caption,
    Rect? origin,
  }) async {
    final bytes = await renderPng(boundary);
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/rupopi_boleh_beli.png');
    await file.writeAsBytes(bytes, flush: true);
    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'image/png')],
      text: caption,
      sharePositionOrigin: origin,
    );
  }
}
