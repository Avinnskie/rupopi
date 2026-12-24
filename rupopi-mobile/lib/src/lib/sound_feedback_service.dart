import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

/// Plays crisp offline fintech audio chimes (DANA-inspired ascending bell) and
/// tactile haptic feedback with safe fallback in headless/test environments.
class SoundFeedbackService {
  SoundFeedbackService._();

  static final AudioPlayer _successPlayer = AudioPlayer();
  static final AudioPlayer _popPlayer = AudioPlayer();
  static bool _configured = false;

  static Future<void> _ensureConfigured() async {
    if (_configured) return;
    _configured = true;
    try {
      await _successPlayer.setReleaseMode(ReleaseMode.stop);
      await _popPlayer.setReleaseMode(ReleaseMode.stop);
      await _successPlayer.setVolume(0.95);
      await _popPlayer.setVolume(0.75);
    } catch (_) {
      // Ignore in unit/widget tests where audio platform channel isn't mounted
    }
  }

  static Future<void> playSuccessChime() async {
    try {
      HapticFeedback.mediumImpact();
    } catch (_) {}

    try {
      await _ensureConfigured();
      await _successPlayer.stop();
      await _successPlayer.play(
        AssetSource('sounds/saku_success.wav'),
        mode: PlayerMode.lowLatency,
      );
    } catch (_) {
      // Safe silent fallback if audio unavailable
    }
  }

  static Future<void> playPop() async {
    try {
      HapticFeedback.lightImpact();
    } catch (_) {}

    try {
      await _ensureConfigured();
      await _popPlayer.stop();
      await _popPlayer.play(
        AssetSource('sounds/saku_pop.wav'),
        mode: PlayerMode.lowLatency,
      );
    } catch (_) {}
  }

  static void hapticTick() {
    try {
      HapticFeedback.selectionClick();
    } catch (_) {}
  }
}
