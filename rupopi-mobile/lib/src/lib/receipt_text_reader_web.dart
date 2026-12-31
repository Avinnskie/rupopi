import 'dart:js_interop';

@JS('rupopiReceiptOcr.read')
external JSPromise<JSString> _read(String url, int width);

@JS('rupopiReceiptOcr.warmUp')
external void _warmUp();

/// Membaca struk di browser, lihat `web/ocr/receipt_ocr.js`. Fotonya tidak
/// dikirim ke mana pun.
///
/// [url] alamat `blob:` dari foto yang dipilih, dan [width] lebar kertasnya
/// saat dibaca. Hasilnya untuk `OcrPiece.decode`.
Future<String> readReceiptInBrowser(String url, {required int width}) async =>
    (await _read(url, width).toDart).toDart;

/// Mengunduh pembacanya lebih dulu, supaya struk pertama tidak lama ditunggu.
void warmUpReceiptReader() {
  try {
    _warmUp();
  } catch (_) {
    // Dicoba lagi saat struknya dibaca, dan di sana kegagalannya disampaikan.
  }
}
