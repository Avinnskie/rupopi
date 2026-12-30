import 'dart:js_interop';

@JS('window.location.reload')
external void _reload();

@JS('window.matchMedia')
external _MediaQueryList _matchMedia(String query);

/// Hanya ada di iPhone dan iPad.
@JS('window.navigator.standalone')
external bool? get _isStandalone;

extension type _MediaQueryList._(JSObject _) implements JSObject {
  external bool get matches;
}

/// Memuat ulang halaman di browser.
void reloadPage() => _reload();

/// Benar kalau versi web dibuka dari ikon di layar utama, bukan dari browser.
bool get isInstalledWebApp =>
    _isStandalone == true ||
    _matchMedia('(display-mode: standalone)').matches;
