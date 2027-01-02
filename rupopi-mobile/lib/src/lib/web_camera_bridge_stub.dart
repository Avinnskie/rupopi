import 'web_camera_bridge.dart';

Future<WebCameraOpenResult> openWebCamera() async =>
    const WebCameraOpenResult(status: WebCameraOpenStatus.unavailable);

void attachWebCamera(Object containerElement) {}

Future<String?> captureWebCameraPhoto() async => null;

Future<bool> setWebCameraTorch(bool enabled) async => false;

Future<void> stopWebCamera() async {}
