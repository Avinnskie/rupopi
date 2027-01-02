import 'dart:convert';
import 'dart:js_interop';

import 'web_camera_bridge.dart';

@JS('rupopiCamera.open')
external JSPromise<JSString> _open();

@JS('rupopiCamera.attach')
external void _attach(JSAny container);

@JS('rupopiCamera.capture')
external JSPromise<JSString?> _capture();

@JS('rupopiCamera.setTorch')
external JSPromise<JSBoolean> _setTorch(JSBoolean enabled);

@JS('rupopiCamera.stop')
external void _stop();

/// Membuka kamera belakang langsung di browser, lihat `web/camera.js`.
Future<WebCameraOpenResult> openWebCamera() async {
  try {
    final raw = (await _open().toDart).toDart;
    final parsed = jsonDecode(raw);
    if (parsed is! Map<String, dynamic>) {
      return const WebCameraOpenResult(status: WebCameraOpenStatus.unavailable);
    }
    final status = switch (parsed['status']) {
      'ready' => WebCameraOpenStatus.ready,
      'permissionDenied' => WebCameraOpenStatus.permissionDenied,
      _ => WebCameraOpenStatus.unavailable,
    };
    return WebCameraOpenResult(
      status: status,
      supportsTorch: parsed['supportsTorch'] == true,
    );
  } catch (_) {
    return const WebCameraOpenResult(status: WebCameraOpenStatus.unavailable);
  }
}

/// Menempelkan elemen `<video>` kamera aktif ke kontainer `HtmlElementView`.
void attachWebCamera(Object containerElement) {
  try {
    _attach(containerElement as JSAny);
  } catch (_) {}
}

/// Mengambil foto struk dari kamera web aktif. Mengembalikan alamat `blob:`.
Future<String?> captureWebCameraPhoto() async {
  try {
    final result = await _capture().toDart;
    return result?.toDart;
  } catch (_) {
    return null;
  }
}

/// Menyalakan atau mematikan lampu kilat (torch) di browser yang mendukung.
Future<bool> setWebCameraTorch(bool enabled) async {
  try {
    return (await _setTorch(enabled.toJS).toDart).toDart;
  } catch (_) {
    return false;
  }
}

/// Menghentikan seluruh stream kamera web dan melepas izin perangkat.
Future<void> stopWebCamera() async {
  try {
    _stop();
  } catch (_) {}
}
