import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Plays crisp offline fintech audio chimes (DANA-inspired ascending bell) and
/// tactile haptic feedback with safe fallback in headless/test environments.
class SoundFeedbackService {
  SoundFeedbackService._();

  static final AudioPlayer _successPlayer = AudioPlayer();
  static final AudioPlayer _popPlayer = AudioPlayer();
  static bool _configured = false;

  /// Bunyi pendek seperti ini tidak boleh menghentikan musik yang sedang
  /// diputar. Bawaan pemutarnya meminta suara lain berhenti.
  static Future<void> _playOverMusic(AudioPlayer player) async {
    if (kIsWeb) return;
    await player.setAudioContext(
      AudioContext(
        android: const AudioContextAndroid(
          contentType: AndroidContentType.sonification,
          audioFocus: AndroidAudioFocus.none,
        ),
        iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
      ),
    );
  }

  static Future<void> _ensureConfigured() async {
    if (_configured) return;
    _configured = true;
    try {
      await _playOverMusic(_successPlayer);
      await _playOverMusic(_popPlayer);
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

  /// Suara Rupi saat disentuh. Empat versi dengan nada sedikit berbeda, karena
  /// bunyi yang persis sama di setiap sentuhan terdengar seperti mesin.
  static const _rupiSounds = [
    'sounds/rupi_1.wav',
    'sounds/rupi_2.wav',
    'sounds/rupi_3.wav',
    'sounds/rupi_4.wav',
  ];
  static final List<AudioPlayer> _rupiPlayers = [];
  static final _random = Random();
  static Future<void>? _rupiLoading;
  static int _lastRupi = -1;

  /// Dipanggil saat jari baru menyentuh Rupi, supaya bunyinya sudah siap ketika
  /// jarinya diangkat.
  static Future<void> prepareRupi() => _rupiLoading ??= _loadRupi();

  static Future<void> _loadRupi() async {
    try {
      for (final sound in _rupiSounds) {
        final player = AudioPlayer();
        await player.setPlayerMode(PlayerMode.lowLatency);
        await _playOverMusic(player);
        await player.setReleaseMode(ReleaseMode.stop);
        await player.setVolume(0.85);
        await player.setSource(AssetSource(sound));
        _rupiPlayers.add(player);
      }
    } catch (_) {
      // Rupi tetap melompat walau tanpa suara.
    }
    // Yang gagal dimuat dicoba lagi di sentuhan berikutnya.
    if (_rupiPlayers.isEmpty) _rupiLoading = null;
  }

  static Future<void> playRupi() async {
    try {
      HapticFeedback.lightImpact();
    } catch (_) {}

    await prepareRupi();
    if (_rupiPlayers.isEmpty) return;
    _lastRupi = nextRupi(_lastRupi, _rupiPlayers.length, _random);
    final player = _rupiPlayers[_lastRupi];
    try {
      await player.stop();
      await player.resume();
    } catch (_) {}
  }

  /// Versi berikutnya, tidak pernah sama dengan [last].
  @visibleForTesting
  static int nextRupi(int last, int count, Random random) {
    if (count < 2) return 0;
    if (last < 0) return random.nextInt(count);
    return (last + 1 + random.nextInt(count - 1)) % count;
  }

  static void hapticTick() {
    try {
      HapticFeedback.selectionClick();
    } catch (_) {}
  }
}
