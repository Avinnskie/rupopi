import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:sakuflow/src/lib/biometric_service.dart';
import 'package:sakuflow/src/lib/pin_secret.dart';
import 'package:sakuflow/src/lib/recents_privacy_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Berapa lama Rupopi boleh ditinggal sebelum terkunci lagi.
enum AppLockDelay {
  immediately(Duration.zero, 'Langsung'),
  oneMinute(Duration(minutes: 1), '1 menit'),
  fiveMinutes(Duration(minutes: 5), '5 menit');

  const AppLockDelay(this.duration, this.label);

  final Duration duration;
  final String label;
}

enum PinCheck { ok, wrong, lockedOut }

/// Kunci aplikasi: PIN 6 angka, sidik jari atau wajah, dan kapan layar harus
/// ditutup. Kunci berlaku untuk perangkat ini, bukan untuk satu akun.
class AppLockProvider extends ChangeNotifier {
  AppLockProvider({
    this._biometrics = const BiometricService(),
    this._recents = const RecentsPrivacyService(),
    this._pinIterations = PinSecret.defaultIterations,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  static const _prefsKey = 'rupopi_app_lock_v1';

  /// Salah sampai kali ke-5 harus menunggu, lalu jedanya makin panjang.
  static const int attemptsBeforePause = 5;
  static const List<Duration> _pauses = [
    Duration(seconds: 30),
    Duration(minutes: 1),
    Duration(minutes: 5),
    Duration(minutes: 15),
  ];

  final BiometricService _biometrics;
  final RecentsPrivacyService _recents;
  final DateTime Function() _clock;
  final int _pinIterations;

  PinSecret? _secret;
  bool _isReady = false;
  bool _isLocked = false;
  bool _isCovered = false;
  bool _biometricEnabled = false;
  bool _isAuthenticating = false;
  bool _wantsBiometricPrompt = false;
  bool _systemHidesRecents = false;
  bool _awaitingRelogin = false;
  bool _needsNewPin = false;
  BiometricKind _biometricKind = BiometricKind.none;
  AppLockDelay _delay = AppLockDelay.oneMinute;
  String? _recoveryUid;
  int _failedAttempts = 0;
  DateTime? _pausedUntil;
  DateTime? _backgroundedAt;
  VoidCallback? _heldAction;

  bool get isReady => _isReady;
  bool get isEnabled => _secret != null;
  bool get isLocked => _isLocked;

  /// Layar ditutup sementara supaya angka tidak terlihat di daftar aplikasi.
  bool get isCovered => _isCovered;
  AppLockDelay get delay => _delay;
  BiometricKind get biometricKind => _biometricKind;
  bool get canUseBiometric => _biometricEnabled && _biometricKind.isAvailable;
  bool get isAwaitingRelogin => _awaitingRelogin;

  /// Akun yang boleh membuat ulang PIN dengan masuk lagi. `null` berarti PIN
  /// dibuat di mode tamu.
  String? get recoveryUid => _recoveryUid;

  int get attemptsLeft => math.max(0, attemptsBeforePause - _failedAttempts);

  Duration get pauseLeft {
    final until = _pausedUntil;
    if (until == null) return Duration.zero;
    final left = until.difference(_clock());
    if (left <= Duration.zero) return Duration.zero;
    // Jam HP yang dimundurkan tidak boleh membuat jedanya jadi berjam-jam.
    final longest = _pauseFor(_failedAttempts);
    return left > longest ? longest : left;
  }

  String get summary {
    if (!isEnabled) return 'Lindungi catatanmu dengan PIN';
    return canUseBiometric
        ? 'PIN, ${_biometricKind.inSentence}'
        : 'PIN aktif';
  }

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw != null) {
        final map = jsonDecode(raw) as Map<String, dynamic>;
        _secret = PinSecret.decode(map['pin'] as String?);
        _biometricEnabled = map['biometric'] == true;
        _delay = AppLockDelay.values.asNameMap()[map['delay']] ??
            AppLockDelay.oneMinute;
        _recoveryUid = map['recoveryUid'] as String?;
        _awaitingRelogin = map['awaitingRelogin'] == true;
        _failedAttempts = (map['failed'] as num?)?.toInt() ?? 0;
        final until = (map['pausedUntil'] as num?)?.toInt();
        _pausedUntil = until == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(until);
      }
    } catch (_) {
      _secret = null;
    }
    if (isEnabled) {
      _isLocked = true;
      _wantsBiometricPrompt = true;
      _systemHidesRecents = await _recents.setHidden(true);
      _biometricKind = await _biometrics.availableKind();
    }
    _isReady = true;
    notifyListeners();
  }

  Future<void> refreshBiometricKind() async {
    final kind = await _biometrics.availableKind();
    if (kind == _biometricKind) return;
    _biometricKind = kind;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Mengatur kunci
  // ---------------------------------------------------------------------------

  Future<void> enable(String pin, {String? recoveryUid}) async {
    _secret = PinSecret.create(pin, iterations: _pinIterations);
    _recoveryUid = recoveryUid;
    _awaitingRelogin = false;
    _clearFailures();
    notifyListeners();
    await _save();
    _systemHidesRecents = await _recents.setHidden(true);
    await refreshBiometricKind();
  }

  Future<void> changePin(String pin) async {
    if (!isEnabled) return;
    _secret = PinSecret.create(pin, iterations: _pinIterations);
    _clearFailures();
    notifyListeners();
    await _save();
  }

  Future<void> disable() async {
    _secret = null;
    _isLocked = false;
    _isCovered = false;
    _biometricEnabled = false;
    _recoveryUid = null;
    _awaitingRelogin = false;
    _backgroundedAt = null;
    _delay = AppLockDelay.oneMinute;
    _clearFailures();
    notifyListeners();
    _releaseHeldAction();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefsKey);
    await _recents.setHidden(false);
    _systemHidesRecents = false;
  }

  Future<void> setDelay(AppLockDelay value) async {
    _delay = value;
    notifyListeners();
    await _save();
  }

  /// Menyalakan sidik jari meminta satu kali pindai dulu, supaya jelas
  /// sensornya memang bekerja.
  Future<BiometricResult> setBiometricEnabled(bool value) async {
    if (value) {
      final result = await _runBiometric('Aktifkan buka kunci tanpa PIN');
      if (result != BiometricResult.success) return result;
    }
    _biometricEnabled = value;
    notifyListeners();
    await _save();
    return BiometricResult.success;
  }

  // ---------------------------------------------------------------------------
  // Membuka kunci
  // ---------------------------------------------------------------------------

  /// Mencocokkan PIN dan menghitung percobaan yang salah. Dipakai di layar
  /// kunci dan sebelum mengubah pengaturan kunci.
  Future<PinCheck> verifyPin(String pin) async {
    final secret = _secret;
    if (secret == null) return PinCheck.ok;
    if (pauseLeft > Duration.zero) return PinCheck.lockedOut;
    if (secret.matches(pin)) {
      _clearFailures();
      await _save();
      return PinCheck.ok;
    }
    _failedAttempts++;
    final pause = _pauseFor(_failedAttempts);
    _pausedUntil = pause > Duration.zero ? _clock().add(pause) : null;
    notifyListeners();
    await _save();
    return pause > Duration.zero ? PinCheck.lockedOut : PinCheck.wrong;
  }

  Future<PinCheck> unlockWithPin(String pin) async {
    final result = await verifyPin(pin);
    if (result == PinCheck.ok) await _unlock();
    return result;
  }

  Future<BiometricResult> confirmWithBiometric(String reason) async {
    if (!canUseBiometric) return BiometricResult.unavailable;
    return _runBiometric(reason);
  }

  Future<BiometricResult> unlockWithBiometric() async {
    final result = await confirmWithBiometric('Buka kunci Rupopi');
    if (result == BiometricResult.success) {
      _clearFailures();
      await _unlock();
    } else if (result == BiometricResult.unavailable) {
      _biometricKind = BiometricKind.none;
      notifyListeners();
    }
    return result;
  }

  /// `true` satu kali setiap terkunci, supaya dialog sidik jari muncul sendiri
  /// tetapi tidak berulang setelah dibatalkan.
  bool takeBiometricPrompt() {
    if (!_wantsBiometricPrompt || !_isLocked || !canUseBiometric) return false;
    _wantsBiometricPrompt = false;
    return true;
  }

  // ---------------------------------------------------------------------------
  // Lupa PIN
  // ---------------------------------------------------------------------------

  /// Dipanggil setelah pengguna benar-benar keluar dari akunnya. PIN baru
  /// dihapus kalau akun yang sama berhasil masuk lagi.
  Future<void> markAwaitingRelogin() async {
    if (!isEnabled || _recoveryUid == null) return;
    _awaitingRelogin = true;
    await _save();
  }

  /// Mengikuti akun yang sedang aktif.
  Future<void> handleAccount(String? uid) async {
    if (!isEnabled || uid == null) return;
    if (_awaitingRelogin && uid == _recoveryUid) {
      _needsNewPin = true;
      await disable();
      return;
    }
    if (!_isLocked && uid != _recoveryUid) {
      _recoveryUid = uid;
      await _save();
    }
  }

  bool takeNeedsNewPin() {
    final value = _needsNewPin;
    _needsNewPin = false;
    return value;
  }

  // ---------------------------------------------------------------------------
  // Siklus aplikasi
  // ---------------------------------------------------------------------------

  void handleLifecycle(AppLifecycleState state) {
    if (!isEnabled) return;
    switch (state) {
      case AppLifecycleState.inactive:
        if (!_systemHidesRecents && !_isAuthenticating) _setCovered(true);
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        _backgroundedAt ??= _clock();
        _setCovered(true);
      case AppLifecycleState.resumed:
        _handleResumed();
      case AppLifecycleState.detached:
        break;
    }
  }

  void _handleResumed() {
    final since = _backgroundedAt;
    _backgroundedAt = null;
    _isCovered = false;
    if (since != null) {
      final away = _clock().difference(since);
      if (_isLocked || away.isNegative || away >= _delay.duration) {
        _isLocked = true;
        _wantsBiometricPrompt = true;
        unawaited(refreshBiometricKind());
      }
    }
    notifyListeners();
    if (!_isLocked) _releaseHeldAction();
  }

  /// Ketukan notifikasi dan widget menunggu sampai kunci terbuka. Hanya yang
  /// terakhir disimpan, supaya layarnya tidak menumpuk.
  void runWhenUnlocked(VoidCallback action) {
    if (isEnabled && (_isLocked || _backgroundedAt != null)) {
      _heldAction = action;
      return;
    }
    action();
  }

  // ---------------------------------------------------------------------------

  Future<BiometricResult> _runBiometric(String reason) async {
    if (_isAuthenticating) return BiometricResult.cancelled;
    _isAuthenticating = true;
    try {
      return await _biometrics.authenticate(reason: reason);
    } finally {
      _isAuthenticating = false;
    }
  }

  Future<void> _unlock() async {
    _isLocked = false;
    _isCovered = false;
    _wantsBiometricPrompt = false;
    _awaitingRelogin = false;
    notifyListeners();
    _releaseHeldAction();
    await _save();
  }

  void _releaseHeldAction() {
    final action = _heldAction;
    if (action == null) return;
    _heldAction = null;
    WidgetsBinding.instance.addPostFrameCallback((_) => action());
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _setCovered(bool value) {
    if (_isCovered == value) return;
    _isCovered = value;
    notifyListeners();
  }

  void _clearFailures() {
    _failedAttempts = 0;
    _pausedUntil = null;
  }

  static Duration _pauseFor(int failures) {
    final step = failures - attemptsBeforePause;
    if (step < 0) return Duration.zero;
    return _pauses[math.min(step, _pauses.length - 1)];
  }

  Future<void> _save() async {
    final secret = _secret;
    if (secret == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKey,
        jsonEncode({
          'pin': secret.encode(),
          'biometric': _biometricEnabled,
          'delay': _delay.name,
          'recoveryUid': _recoveryUid,
          'awaitingRelogin': _awaitingRelogin,
          'failed': _failedAttempts,
          'pausedUntil': _pausedUntil?.millisecondsSinceEpoch,
        }),
      );
    } catch (_) {
      // Penyimpanan tidak tersedia: kunci tetap berlaku sampai app ditutup.
    }
  }
}
