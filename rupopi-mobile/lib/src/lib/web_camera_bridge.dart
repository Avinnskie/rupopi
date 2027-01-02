export 'web_camera_bridge_stub.dart'
    if (dart.library.js_interop) 'web_camera_bridge_web.dart';

/// Status pembukaan kamera langsung di browser.
enum WebCameraOpenStatus {
  ready,
  permissionDenied,
  unavailable,
}

/// Hasil pembukaan kamera langsung di browser.
class WebCameraOpenResult {
  const WebCameraOpenResult({
    required this.status,
    this.supportsTorch = false,
  });

  final WebCameraOpenStatus status;
  final bool supportsTorch;
}
