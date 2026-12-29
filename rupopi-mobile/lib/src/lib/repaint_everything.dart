import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Menggambar ulang seluruh layar setelah tema terang atau gelap berganti.
///
/// Warna Rupopi dibaca saat digambar, jadi widget `const` tidak tahu bahwa
/// warnanya sudah lain. Semuanya diminta menggambar ulang di tempatnya
/// masing-masing: halaman yang terbuka, isian formulir, dan posisi gulir tetap.
void repaintEverything() {
  final binding = WidgetsBinding.instance;
  final root = binding.rootElement;
  // Belum ada yang tampil, jadi gambar pertamanya sudah memakai warna baru.
  if (root == null) return;
  _rebuild(root);
  binding.renderViews.forEach(_refresh);
}

void _rebuild(Element element) {
  element
    ..markNeedsBuild()
    ..visitChildren(_rebuild);
}

/// Teks dan latar menyimpan hasil gambarnya selama isinya dianggap sama. Isinya
/// dikosongkan sebentar lalu dikembalikan, supaya simpanannya dibuang.
void _refresh(RenderObject node) {
  if (node is RenderParagraph) {
    final text = node.text;
    node
      ..text = const TextSpan()
      ..text = text;
  } else if (node is RenderEditable) {
    final text = node.text;
    node
      ..text = const TextSpan()
      ..text = text;
  } else if (node is RenderDecoratedBox) {
    final decoration = node.decoration;
    node
      ..decoration = const BoxDecoration()
      ..decoration = decoration;
  }
  node
    ..markNeedsPaint()
    ..visitChildren(_refresh);
}
