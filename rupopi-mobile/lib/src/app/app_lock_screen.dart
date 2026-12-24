import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/biometric_service.dart';
import 'package:sakuflow/src/lib/pin_secret.dart';

import '../components/atoms/index.dart';
import '../components/molecules/index.dart';
import '../components/providers/index.dart';

IconData biometricIconFor(BiometricKind kind) => kind == BiometricKind.faceId
    ? Icons.face_rounded
    : Icons.fingerprint_rounded;

/// Layar yang menutup seluruh Rupopi sampai PIN atau sidik jari cocok.
class AppLockScreen extends StatefulWidget {
  const AppLockScreen({
    super.key,
    required this.onSignInAgain,
    required this.onEraseGuestData,
  });

  /// Keluar dari akun supaya pengguna bisa masuk lagi dan membuat PIN baru.
  final Future<void> Function() onSignInAgain;

  /// Menghapus catatan mode tamu, satu-satunya jalan kalau PIN tamu terlupa.
  final Future<void> Function() onEraseGuestData;

  @override
  State<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends State<AppLockScreen> {
  String _pin = '';
  String? _message;
  bool _isError = false;
  bool _isChecking = false;
  int _errorTick = 0;
  Timer? _pauseTimer;
  Timer? _errorTimer;
  late final AppLockProvider _lock;

  @override
  void initState() {
    super.initState();
    _lock = context.read<AppLockProvider>();
    _lock.addListener(_onLockChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onLockChanged());
    // Di sebagian HP sensornya baru siap setelah layar pertama tampil.
    unawaited(_lock.refreshBiometricKind());
  }

  @override
  void dispose() {
    _lock.removeListener(_onLockChanged);
    _pauseTimer?.cancel();
    _errorTimer?.cancel();
    super.dispose();
  }

  void _onLockChanged() {
    if (!mounted) return;
    if (_lock.pauseLeft > Duration.zero) _startPauseTimer();
    final state = WidgetsBinding.instance.lifecycleState;
    final isActive = state == null || state == AppLifecycleState.resumed;
    if (isActive && _lock.takeBiometricPrompt()) unawaited(_useBiometric());
  }

  void _startPauseTimer() {
    if (_pauseTimer?.isActive ?? false) return;
    _pauseTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_lock.pauseLeft == Duration.zero) timer.cancel();
      setState(() {});
    });
    setState(() {});
  }

  void _addDigit(String digit) {
    if (_isChecking || !_lock.isLocked) return;
    if (_pin.length >= PinSecret.pinLength) return;
    _errorTimer?.cancel();
    setState(() {
      _pin += digit;
      _isError = false;
      _message = null;
    });
    if (_pin.length == PinSecret.pinLength) unawaited(_check());
  }

  void _removeDigit() {
    if (_isChecking || _pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  Future<void> _check() async {
    _isChecking = true;
    // Beri waktu supaya titik keenam sempat terlihat.
    await Future<void>.delayed(const Duration(milliseconds: 90));
    final result = await _lock.unlockWithPin(_pin);
    _isChecking = false;
    if (!mounted || result == PinCheck.ok) return;

    HapticFeedback.heavyImpact();
    setState(() {
      _pin = '';
      _isError = true;
      _errorTick++;
      _message = result == PinCheck.lockedOut
          ? null
          : switch (_lock.attemptsLeft) {
              0 || > 3 => 'PIN salah. Coba lagi.',
              final left => 'PIN salah. Tinggal $left percobaan.',
            };
    });
    _errorTimer?.cancel();
    _errorTimer = Timer(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => _isError = false);
    });
  }

  Future<void> _useBiometric() async {
    final result = await _lock.unlockWithBiometric();
    if (!mounted) return;
    setState(() {
      _isError = false;
      _message = switch (result) {
        BiometricResult.lockedOut =>
          'Sensor terkunci sementara. Pakai PIN dulu.',
        BiometricResult.unavailable =>
          'Sensor di HP ini sedang tidak aktif. Pakai PIN.',
        _ => null,
      };
    });
  }

  String _countdown(Duration left) {
    final total = left.inSeconds + (left.inMilliseconds % 1000 > 0 ? 1 : 0);
    final minutes = total ~/ 60;
    final seconds = (total % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final lock = context.watch<AppLockProvider>();
    final pause = lock.pauseLeft;
    final isPaused = pause > Duration.zero;

    return Scaffold(
      backgroundColor: SakuColors.canvas,
      body: SafeArea(
        child: PinEntryView(
          title: isPaused ? 'Istirahat sebentar' : 'Masukkan PIN',
          filled: _pin.length,
          message: isPaused
              ? 'Terlalu banyak percobaan. Coba lagi dalam ${_countdown(pause)}.'
              : _message,
          isError: _isError && !isPaused,
          errorTick: _errorTick,
          enabled: !isPaused,
          mood: isPaused
              ? RupiMood.sleepy
              : _isError
                  ? RupiMood.cautious
                  : RupiMood.happy,
          onDigit: _addDigit,
          onBackspace: _removeDigit,
          onBiometric: lock.canUseBiometric ? _useBiometric : null,
          biometricLabel: lock.biometricKind.inSentence,
          biometricIcon: biometricIconFor(lock.biometricKind),
          footer: TextButton(
            onPressed: () => _openForgotSheet(lock.recoveryUid != null),
            style: TextButton.styleFrom(
              foregroundColor: SakuColors.inkSecondary,
            ),
            child: const Text(
              'Lupa PIN?',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openForgotSheet(bool canSignInAgain) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SakuColors.surface,
      builder: (_) => _ForgotPinSheet(
        canSignInAgain: canSignInAgain,
        onConfirm:
            canSignInAgain ? widget.onSignInAgain : widget.onEraseGuestData,
      ),
    );
  }
}

class _ForgotPinSheet extends StatefulWidget {
  const _ForgotPinSheet({
    required this.canSignInAgain,
    required this.onConfirm,
  });

  final bool canSignInAgain;
  final Future<void> Function() onConfirm;

  @override
  State<_ForgotPinSheet> createState() => _ForgotPinSheetState();
}

class _ForgotPinSheetState extends State<_ForgotPinSheet> {
  final _confirmCtrl = TextEditingController();
  String? _error;
  bool _isBusy = false;

  @override
  void dispose() {
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!widget.canSignInAgain &&
        _confirmCtrl.text.trim().toUpperCase() != 'HAPUS') {
      setState(() => _error = 'Ketik kata HAPUS dengan benar.');
      return;
    }
    setState(() => _isBusy = true);
    try {
      await widget.onConfirm();
    } catch (_) {
      if (!mounted) return;
      setState(() => _isBusy = false);
      SakuToast.warning(
        context,
        title: 'Belum berhasil',
        subtitle: 'Periksa koneksimu, lalu coba lagi.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final signIn = widget.canSignInAgain;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SheetHandle(),
            const Text(
              'Lupa PIN?',
              style: TextStyle(
                color: SakuColors.ink,
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              signIn
                  ? 'Masuk ulang ke akunmu, lalu buat PIN baru. Catatanmu tetap tersimpan di akun.'
                  : 'PIN ini dibuat di mode tamu, jadi tidak ada akun untuk memulihkannya. Satu-satunya jalan adalah menghapus semua catatan mode tamu di HP ini, dan catatan itu tidak bisa dikembalikan.',
              style: const TextStyle(
                color: SakuColors.inkMuted,
                fontSize: 13,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 16),
            if (!signIn) ...[
              AppTextField(
                controller: _confirmCtrl,
                label: 'Ketik HAPUS untuk konfirmasi',
                hint: 'HAPUS',
                prefixIcon: Icons.warning_amber_rounded,
                errorText: _error,
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
              ),
              const SizedBox(height: 16),
            ],
            PillButton(
              label: signIn ? 'Masuk Ulang' : 'Hapus Catatan Tamu',
              variant: signIn
                  ? PillButtonVariant.darkSolid
                  : PillButtonVariant.danger,
              expand: true,
              isLoading: _isBusy,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
