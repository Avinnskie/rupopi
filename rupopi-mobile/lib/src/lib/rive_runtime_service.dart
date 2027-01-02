import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:rive/rive.dart';

import 'rupopi_assets.dart';

/// Manages safe initialization of the Rive 0.14 native runtime and checks
/// whether a compiled `assets/rive/rupi_mascot.riv` state machine file is
/// bundled so Rupopi can seamlessly render native Rive (with zero first-frame
/// flash once warmed up) or fall back cleanly to its articulated vector rig.
class RiveRuntimeService {
  RiveRuntimeService._();

  static const Duration _initTimeout = Duration(seconds: 4);
  static Future<bool>? _readyFuture;
  static bool _isDefaultReadySync = false;

  /// Synchronous readiness hint populated by [warmUp] during app startup so
  /// [RupiInteractiveMascot] can mount [RiveWidgetBuilder] on frame 1 when a
  /// `.riv` file is bundled.
  static bool get isDefaultMascotReadySync => _isDefaultReadySync;

  /// Verifies the 4-byte ASCII `RIVE` header (`0x52 0x49 0x56 0x45`).
  ///
  /// On Web SPA hosting (e.g. Firebase Hosting rewrites `** -> /index.html`),
  /// requesting a missing `.riv` asset returns HTTP 200 HTML instead of 404.
  /// Checking the magic header guarantees HTML is never fed to `rive_native`
  /// (which otherwise downloads WASM from jsDelivr and logs `Bad header`).
  @visibleForTesting
  static bool hasValidRiveHeader(ByteData data) {
    if (data.lengthInBytes < 16) return false;
    final bytes = data.buffer.asUint8List(data.offsetInBytes, 4);
    return bytes[0] == 0x52 && // 'R'
        bytes[1] == 0x49 && // 'I'
        bytes[2] == 0x56 && // 'V'
        bytes[3] == 0x45; // 'E'
  }

  @visibleForTesting
  static void resetForTesting() {
    _readyFuture = null;
    _isDefaultReadySync = false;
  }

  /// Pre-warms Rive native initialization and probes `assets/rive/rupi_mascot.riv`.
  /// Safe to call in headless tests and on platforms without native Rive support.
  static Future<bool> warmUp() {
    return isMascotRiveAvailable();
  }

  /// Returns `true` only when `assets/rive/rupi_mascot.riv` exists with a valid
  /// `RIVE` binary header AND `RiveNative.init()` succeeds within [_initTimeout].
  static Future<bool> isMascotRiveAvailable({
    String assetPath = RupopiAssets.riveMascot,
  }) {
    if (assetPath != RupopiAssets.riveMascot) {
      return _probe(assetPath);
    }
    return _readyFuture ??= _probe(assetPath).then((ready) {
      _isDefaultReadySync = ready;
      return ready;
    });
  }

  static Future<bool> _probe(String assetPath) async {
    if (assetPath.trim().isEmpty) return false;
    try {
      final data = await rootBundle.load(assetPath);
      if (!hasValidRiveHeader(data)) return false;
    } catch (_) {
      return false;
    }

    try {
      return await RiveNative.init().timeout(
        _initTimeout,
        onTimeout: () => false,
      );
    } catch (_) {
      return false;
    }
  }
}
