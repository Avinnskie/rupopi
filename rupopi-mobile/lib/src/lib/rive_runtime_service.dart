import 'package:flutter/services.dart';
import 'package:rive/rive.dart';

import 'rupopi_assets.dart';

/// Manages safe initialization of the Rive 0.14 native runtime and checks
/// whether a compiled `assets/rive/rupi_mascot.riv` state machine file is
/// bundled so Rupopi can seamlessly render native Rive (with zero first-frame
/// flash once warmed up) or fall back cleanly to its articulated vector rig.
class RiveRuntimeService {
  RiveRuntimeService._();

  static Future<bool>? _readyFuture;
  static bool _isDefaultReadySync = false;

  /// Synchronous readiness hint populated by [warmUp] during app startup so
  /// [RupiInteractiveMascot] can mount [RiveWidgetBuilder] on frame 1 when a
  /// `.riv` file is bundled.
  static bool get isDefaultMascotReadySync => _isDefaultReadySync;

  /// Pre-warms Rive native initialization and probes `assets/rive/rupi_mascot.riv`.
  /// Safe to call in headless tests and on platforms without native Rive support.
  static Future<bool> warmUp() {
    return isMascotRiveAvailable();
  }

  /// Returns `true` only when `assets/rive/rupi_mascot.riv` exists in the
  /// Flutter asset bundle AND `RiveNative.init()` succeeds on the current host.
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
    try {
      final data = await rootBundle.load(assetPath);
      if (data.lengthInBytes < 16) return false;
    } catch (_) {
      return false;
    }

    try {
      return await RiveNative.init();
    } catch (_) {
      return false;
    }
  }
}
