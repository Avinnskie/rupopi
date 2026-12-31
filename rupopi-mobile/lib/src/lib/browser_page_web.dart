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

@JS('rupopiInstall.canOffer')
external bool _canOfferInstall();

@JS('rupopiInstall.open')
external void _openInstall();

extension type _MediaQueryList._(JSObject _) implements JSObject {
  external bool get matches;
}

/// Memuat ulang halaman di browser.
void reloadPage() => _reload();

/// Benar kalau versi web dibuka dari ikon di layar utama, bukan dari browser.
bool get isInstalledWebApp =>
    _isStandalone == true ||
    _matchMedia('(display-mode: standalone)').matches;

/// Benar kalau Rupopi dibuka dari browser HP dan belum dipasang. Yang
/// mengaturnya `web/install.js`.
bool get canInstallWebApp {
  try {
    return _canOfferInstall();
  } catch (_) {
    return false;
  }
}

/// Memasang Rupopi ke layar utama, atau membuka panduannya kalau browsernya
/// tidak bisa memasang langsung.
void installWebApp() => _openInstall();

/// Informasi perangkat yang dilaporkan browser untuk membedakan HP dan komputer.
String get browserUserAgent => _userAgent ?? '';
String get browserPlatform => _platform ?? '';
int get browserMaxTouchPoints => _maxTouchPoints ?? 0;
