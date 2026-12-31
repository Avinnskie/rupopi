import 'dart:async';

import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// [alternates] berisi semua kemungkinan yang didengar ponsel, yang paling
/// yakin lebih dulu dan sudah termasuk [recognizedWords].
typedef VoiceResultCallback =
    void Function(
      String recognizedWords, {
      required bool isFinal,
      List<String>? alternates,
    });

/// Kenapa mikrofon berhenti tanpa hasil.
enum VoiceIssue {
  notHeard,
  noPermission,
  offline,
  noLanguage,
  unavailable;

  static VoiceIssue fromCode(String code) {
    final c = code.toLowerCase();
    bool has(String part) => c.contains(part);
    if (has('no_match') || has('speech_timeout') || has('no speech')) {
      return notHeard;
    }
    if (has('permission') || has('not authorized') || has('denied')) {
      return noPermission;
    }
    if (has('language')) return noLanguage;
    if (has('network') || has('server') || has('too_many')) return offline;
    return unavailable;
  }
}

/// Lapisan tipis di atas pengenal suara ponsel supaya halaman Catat Suara
/// tidak bergantung pada plugin dan bisa diuji.
abstract class VoiceSpeechClient {
  Future<bool> initialize({
    required ValueChanged<String> onStatus,
    required ValueChanged<String> onError,
  });

  /// [phrases] membantu ponsel mengenali nama dompet dan toko langganan.
  /// [pauseAfter] menentukan berapa lama diam ditunggu setelah kata-kata itu.
  Future<bool> startListening({
    required VoiceResultCallback onResult,
    required ValueChanged<double> onSoundLevel,
    List<String> phrases = const [],
    Duration Function(String words)? pauseAfter,
  });

  Future<void> stopListening();

  Future<void> cancelListening();
}

/// Pengenal suara bawaan Android dan iOS lewat `speech_to_text`.
class DeviceVoiceSpeechClient implements VoiceSpeechClient {
  /// [knownLocale] adalah hasil pencarian bahasa yang pernah disimpan dari
  /// [onLocaleFound]. Dengan itu mikrofon langsung menyala, tanpa menunggu
  /// daftar bahasa dari ponsel.
  DeviceVoiceSpeechClient({
    SpeechToText? speech,
    String? knownLocale,
    this.onLocaleFound,
  }) : _speech = speech ?? SpeechToText() {
    _indonesianLocale ??= knownLocale;
  }

  final ValueChanged<String>? onLocaleFound;

  /// Waktu untuk berpikir sebelum kata pertama.
  static const firstWordWait = Duration(seconds: 9);
  static const _longestSession = Duration(seconds: 60);
  static const _defaultPause = Duration(milliseconds: 3500);

  /// Hasil akhir biasanya lebih rapi daripada hasil sementara.
  static const _finalWait = Duration(milliseconds: 2000);

  static String? _indonesianLocale;

  final SpeechToText _speech;
  bool _initialized = false;

  ValueChanged<String>? _onStatus;
  ValueChanged<String>? _onError;
  VoiceResultCallback? _onResult;
  ValueChanged<double>? _onSoundLevel;
  Duration Function(String words)? _pauseAfter;
  List<String> _phrases = const [];

  /// Naik setiap mulai mendengar, supaya kabar dari sesi lama diabaikan.
  int _session = 0;
  bool _isRunning = false;
  bool _hasStarted = false;
  bool _isRetry = false;
  String _words = '';
  List<String> _alternates = const [];
  Timer? _silence;

  @override
  Future<bool> initialize({
    required ValueChanged<String> onStatus,
    required ValueChanged<String> onError,
  }) async {
    _onStatus = onStatus;
    _onError = onError;
    try {
      final ready = await _speech.initialize(
        onStatus: _handleStatus,
        onError: (error) => _handleError(error.errorMsg),
      );
      if (!ready) {
        onError('error_permission');
        return false;
      }
      // Plugin hanya memasang pendengar pada pemanggilan pertama selama
      // aplikasi hidup. Tanpa ini, halaman yang dibuka kedua kali tidak
      // pernah tahu kapan mikrofon berhenti.
      _speech
        ..statusListener = _handleStatus
        ..errorListener = (error) => _handleError(error.errorMsg);
      _initialized = true;
      _indonesianLocale ??= await _findIndonesian();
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

  /// Android memakai id_ID, id-ID, atau in_ID tergantung versinya.
  Future<String> _findIndonesian() async {
    try {
      final locales = await _speech.locales().timeout(
        const Duration(seconds: 2),
      );
      final ids = [for (final l in locales) l.localeId];
      bool matches(String id, String pattern) =>
          id.toLowerCase().replaceAll('-', '_').startsWith(pattern);
      for (final pattern in const ['id_id', 'in_id', 'id_', 'in_']) {
        for (final id in ids) {
          if (matches(id, pattern)) {
            onLocaleFound?.call(id);
            return id;
          }
        }
      }
    } catch (_) {
      // Daftar bahasa tidak wajib ada; id_ID dikenal di semua ponsel.
    }
    return 'id_ID';
  }

  @override
  Future<bool> startListening({
    required VoiceResultCallback onResult,
    required ValueChanged<double> onSoundLevel,
    List<String> phrases = const [],
    Duration Function(String words)? pauseAfter,
  }) async {
    if (!_initialized) return false;
    _onResult = onResult;
    _onSoundLevel = onSoundLevel;
    _pauseAfter = pauseAfter;
    _phrases = phrases.take(100).toList();
    _isRetry = false;
    return _listen();
  }

  Future<bool> _listen({bool onDevice = false}) async {
    final session = ++_session;
    _words = '';
    _alternates = const [];
    _hasStarted = false;
    _isRunning = true;
    _silence?.cancel();
    try {
      // Sesi Android yang belum benar-benar tutup membuat sesi baru gagal
      // tanpa pesan apa pun.
      if (_speech.isListening) await _speech.cancel();
      if (session != _session) return false;
      await _speech.listen(
        onResult: (result) => _handleResult(session, result),
        onSoundLevelChange: _handleSoundLevel,
        listenOptions: SpeechListenOptions(
          localeId: _indonesianLocale ?? 'id_ID',
          partialResults: true,
          cancelOnError: true,
          onDevice: onDevice,
          listenMode: ListenMode.dictation,
          listenFor: _longestSession,
          // Jeda diatur sendiri lewat [_waitFor]: hitungan plugin berjalan
          // sejak mikrofon menyala dan makin pendek di kalimat panjang.
          pauseFor: const Duration(seconds: 15),
          contextualPhrases: _phrases.isEmpty ? null : _phrases,
        ),
      );
      if (session != _session) return false;
      _waitFor(firstWordWait);
      // Kalau ponsel menolak diam-diam, kabar "listening" tidak pernah datang.
      Timer(const Duration(milliseconds: 900), () {
        if (session == _session && _isRunning && !_hasStarted) {
          _handleError('error_busy');
        }
      });
      return true;
    } catch (_) {
      _isRunning = false;
      return false;
    }
  }

  void _waitFor(Duration quiet) {
    _silence?.cancel();
    final session = _session;
    _silence = Timer(quiet, () async {
      if (session != _session || !_isRunning) return;
      if (_words.isEmpty) {
        _fail('error_speech_timeout');
        await _cancelQuietly();
      } else {
        await _finish();
      }
    });
  }

  void _handleResult(int session, SpeechRecognitionResult result) {
    if (session != _session || !_isRunning) return;
    final words = result.recognizedWords.trim();
    if (words.isNotEmpty) {
      final isNew = words != _words;
      _words = words;
      _alternates = [
        for (final a in result.alternates)
          if (a.recognizedWords.trim().isNotEmpty) a.recognizedWords.trim(),
      ];
      if (isNew && !result.finalResult) {
        _onResult?.call(words, isFinal: false, alternates: _alternates);
        if (_isRunning) _waitFor(_pauseAfter?.call(words) ?? _defaultPause);
      }
    }
    if (result.finalResult) unawaited(_deliver());
  }

  /// Meminta hasil akhir. Kalau ponsel tidak mengirimnya, pakai yang ada.
  Future<void> _finish() async {
    final session = _session;
    _silence?.cancel();
    try {
      if (_speech.isListening) await _speech.stop();
    } catch (_) {
      // Hasil sementara tetap dipakai di bawah.
    }
    _silence = Timer(_finalWait, () {
      if (session == _session && _isRunning) unawaited(_deliver());
    });
  }

  Future<void> _deliver() async {
    if (!_isRunning) return;
    if (_words.isEmpty) {
      _fail('error_no_match');
    } else {
      _isRunning = false;
      _silence?.cancel();
      _onResult?.call(_words, isFinal: true, alternates: _alternates);
    }
    // Melepas mikrofon sekarang juga, supaya ketukan berikutnya langsung
    // mendengar lagi.
    await _cancelQuietly();
  }

  void _handleStatus(String status) {
    if (status == SpeechToText.listeningStatus) {
      _hasStarted = true;
      if (_isRunning) _onStatus?.call(status);
      return;
    }
    if (!_isRunning || !_hasStarted) return;
    // Mikrofon sudah berhenti: tunggu hasil akhirnya sebentar.
    final session = _session;
    _silence?.cancel();
    _silence = Timer(_finalWait, () {
      if (session == _session && _isRunning) unawaited(_deliver());
    });
  }

  void _handleError(String code) {
    if (!_isRunning) return;
    if (_words.isNotEmpty) {
      unawaited(_deliver());
      return;
    }
    final issue = VoiceIssue.fromCode(code);
    const momentary = ['busy', 'client', 'disconnected'];
    final isMomentary = momentary.any(code.toLowerCase().contains);
    if (!_isRetry && (isMomentary || issue == VoiceIssue.offline)) {
      _isRetry = true;
      final session = _session;
      _silence?.cancel();
      Timer(const Duration(milliseconds: 400), () async {
        if (session != _session || !_isRunning) return;
        // Tanpa sinyal, coba pengenal suara yang ada di ponsel.
        final isListening = await _listen(onDevice: !isMomentary);
        if (!isListening && _isRunning) _fail(code);
      });
      return;
    }
    _fail(code);
  }

  void _fail(String code) {
    _isRunning = false;
    _silence?.cancel();
    _onError?.call(code);
  }

  void _handleSoundLevel(double rawLevel) {
    if (!_isRunning) return;
    // Android melaporkan sekitar -2..10, iOS desibel sekitar -50..0.
    final normalized = rawLevel < 0
        ? ((rawLevel + 45) / 45).clamp(0.0, 1.0)
        : (rawLevel / 10).clamp(0.0, 1.0);
    _onSoundLevel?.call(normalized);
  }

  Future<void> _cancelQuietly() async {
    try {
      if (_speech.isListening) await _speech.cancel();
    } catch (_) {
      // Tidak ada yang perlu dibersihkan kalau salurannya sudah mati.
    }
  }

  @override
  Future<void> stopListening() async {
    if (!_isRunning) return;
    if (_words.isEmpty) {
      _isRunning = false;
      _silence?.cancel();
      await _cancelQuietly();
      return;
    }
    await _finish();
  }

  @override
  Future<void> cancelListening() async {
    _session++;
    _isRunning = false;
    _silence?.cancel();
    await _cancelQuietly();
  }
}
