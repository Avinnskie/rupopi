import 'dart:js_interop';

@JS('window.location.reload')
external void _reload();

@JS('window.matchMedia')
external _MediaQueryList _matchMedia(String query);

/// Hanya ada di iPhone dan iPad.
@JS('window.navigator.standalone')
external bool? get _isStandalone;

@JS('window.navigator.userAgent')
external String? get _userAgent;

@JS('window.navigator.platform')
external String? get _platform;

@JS('window.navigator.maxTouchPoints')
external int? get _maxTouchPoints;

extension type _MediaQueryList._(JSObject _) implements JSObject {
  external bool get matches;
}

/// Memuat ulang halaman di browser.
void reloadPage() => _reload();

/// Benar kalau versi web dibuka dari ikon di layar utama, bukan dari browser.
bool get isInstalledWebApp =>
    _isStandalone == true ||
    _matchMedia('(display-mode: standalone)').matches;

/// Informasi perangkat yang dilaporkan browser untuk membedakan HP dan komputer.
String get browserUserAgent => _userAgent ?? '';
String get browserPlatform => _platform ?? '';
int get browserMaxTouchPoints => _maxTouchPoints ?? 0;
