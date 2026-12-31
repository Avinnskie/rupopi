/// Membaca struk di browser. Di luar web yang membaca ML Kit, lihat
/// `ReceiptOcrService`.
Future<String> readReceiptInBrowser(String url, {required int width}) =>
    throw UnsupportedError('Hanya ada di versi web.');

/// Mengunduh pembacanya lebih dulu, supaya struk pertama tidak lama ditunggu.
void warmUpReceiptReader() {}
