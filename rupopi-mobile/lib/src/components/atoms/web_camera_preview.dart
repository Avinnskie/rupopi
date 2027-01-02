import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:sakuflow/src/lib/web_camera_bridge.dart';

/// Pratinjau kamera langsung di browser (`<video>` via `HtmlElementView`).
/// Dibungkus [IgnorePointer] agar kontrol Flutter di atasnya tetap menangkap
/// sentuhan dengan lancar.
class WebCameraPreview extends StatelessWidget {
  const WebCameraPreview({super.key});

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb) return const SizedBox.shrink();
    return IgnorePointer(
      child: HtmlElementView.fromTagName(
        tagName: 'div',
        onElementCreated: attachWebCamera,
      ),
    );
  }
}
