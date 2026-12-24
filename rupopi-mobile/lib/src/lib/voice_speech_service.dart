import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_to_text.dart';

typedef VoiceResultCallback = void Function(
  String recognizedWords, {
  required bool isFinal,
});

/// Minimal abstraction over on-device speech recognition so [VoiceExpenseSheet]
/// stays cleanly decoupled from platform plugins and fully testable.
abstract class VoiceSpeechClient {
  Future<bool> initialize({
    required ValueChanged<String> onStatus,
    required ValueChanged<String> onError,
  });

  Future<bool> startListening({
    required VoiceResultCallback onResult,
    required ValueChanged<double> onSoundLevel,
  });

  Future<void> stopListening();

  Future<void> cancelListening();
}

/// Real on-device speech client powered by `speech_to_text` (Android & iOS
/// native speech recognition, Rp 0 API cost).
class DeviceVoiceSpeechClient implements VoiceSpeechClient {
  DeviceVoiceSpeechClient({SpeechToText? speech})
      : _speech = speech ?? SpeechToText();

  final SpeechToText _speech;
  bool _initialized = false;
  String _preferredLocaleId = 'id_ID';

  @override
  Future<bool> initialize({
    required ValueChanged<String> onStatus,
    required ValueChanged<String> onError,
  }) async {
    if (_initialized) return true;
    try {
      final ready = await _speech.initialize(
        onStatus: onStatus,
        onError: (err) => onError(err.errorMsg),
      );
      if (!ready) return false;
      _initialized = true;

      // Resolve device's exact Indonesian locale identifier (id_ID / id-ID / in_ID)
      try {
        final locales = await _speech.locales();
        for (final locale in locales) {
          final id = locale.localeId.toLowerCase();
          if (id == 'id_id' || id == 'id-id' || id.startsWith('id_') || id.startsWith('id-') || id.startsWith('in_')) {
            _preferredLocaleId = locale.localeId;
            break;
          }
        }
      } catch (_) {
        _preferredLocaleId = 'id_ID';
      }
      return true;
    } on MissingPluginException {
      onError('plugin_unavailable');
      return false;
    } on PlatformException catch (e) {
      onError(e.message ?? 'platform_error');
      return false;
    } catch (_) {
      onError('init_failed');
      return false;
    }
  }

  @override
  Future<bool> startListening({
    required VoiceResultCallback onResult,
    required ValueChanged<double> onSoundLevel,
  }) async {
    if (!_initialized) return false;
    try {
      await _speech.listen(
        onResult: (res) {
          onResult(res.recognizedWords, isFinal: res.finalResult);
        },
        onSoundLevelChange: (rawLevel) {
          // Android typically reports -2..10; iOS reports dB roughly -50..0.
          // Normalize cleanly into 0.0..1.0 for the visual acoustic halo.
          final normalized = rawLevel < 0
              ? ((rawLevel + 45) / 45).clamp(0.0, 1.0)
              : (rawLevel / 10).clamp(0.0, 1.0);
          onSoundLevel(normalized);
        },
        listenOptions: SpeechListenOptions(
          localeId: _preferredLocaleId,
          partialResults: true,
          cancelOnError: true,
          listenMode: ListenMode.dictation,
          listenFor: const Duration(seconds: 25),
          pauseFor: const Duration(seconds: 4),
        ),
      );
      return true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> stopListening() async {
    try {
      if (_speech.isListening) {
        await _speech.stop();
      }
    } catch (_) {
      // Ignore cleanup errors when platform channel is inactive.
    }
  }

  @override
  Future<void> cancelListening() async {
    try {
      if (_speech.isListening) {
        await _speech.cancel();
      }
    } catch (_) {
      // Ignore cleanup errors when platform channel is inactive.
    }
  }
}
