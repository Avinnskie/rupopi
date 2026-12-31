import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Foto struk dari kamera atau galeri. Di web alamatnya `blob:` milik browser,
/// bukan berkas di HP.
class ReceiptPhoto extends StatelessWidget {
  const ReceiptPhoto(
    this.path, {
    super.key,
    this.fit = BoxFit.cover,
    this.cacheWidth,
  });

  final String path;
  final BoxFit fit;
  final int? cacheWidth;

  static bool exists(String? path) =>
      path != null &&
      path.isNotEmpty &&
      (kIsWeb || File(path).existsSync());

  @override
  Widget build(BuildContext context) => kIsWeb
      ? Image.network(path, fit: fit, cacheWidth: cacheWidth)
      : Image.file(File(path), fit: fit, cacheWidth: cacheWidth);
}
