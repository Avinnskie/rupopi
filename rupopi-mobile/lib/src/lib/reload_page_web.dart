import 'dart:js_interop';

@JS('window.location.reload')
external void _reload();

/// Memuat ulang halaman di browser.
void reloadPage() => _reload();
