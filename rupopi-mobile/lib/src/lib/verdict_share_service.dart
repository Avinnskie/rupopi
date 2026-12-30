import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'app_platform.dart';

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
    final image = await _imageFile(await renderPng(boundary));
    await Share.shareXFiles(
      [image],
      text: caption,
      sharePositionOrigin: origin,
    );
  }

  static Future<XFile> _imageFile(List<int> bytes) async {
    const name = 'rupopi_boleh_beli.png';
    const mimeType = 'image/png';
    if (AppPlatform.isWeb) {
      return XFile.fromData(
        Uint8List.fromList(bytes),
        name: name,
        mimeType: mimeType,
      );
    }
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$name');
    await file.writeAsBytes(bytes, flush: true);
    return XFile(file.path, mimeType: mimeType);
  }
}
