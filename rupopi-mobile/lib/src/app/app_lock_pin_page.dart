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
import 'app_lock_screen.dart';

enum AppLockPinStep { verify, create, confirm, biometric }

/// Halaman untuk membuat, mengganti, dan memastikan PIN.
class AppLockPinPage extends StatefulWidget {
  const AppLockPinPage._({required this.steps, this.verifyTitle});

  final List<AppLockPinStep> steps;
  final String? verifyTitle;

  static Future<bool> create(BuildContext context) =>
      _open(context, const [AppLockPinStep.create, AppLockPinStep.confirm]);

  static Future<bool> change(BuildContext context) => _open(
        context,
        const [AppLockPinStep.verify, AppLockPinStep.create, AppLockPinStep.confirm],
        verifyTitle: 'Masukkan PIN sekarang',
      );

  static Future<bool> verify(BuildContext context, {required String title}) =>
      _open(context, const [AppLockPinStep.verify], verifyTitle: title);

  static Future<bool> _open(
    BuildContext context,
    List<AppLockPinStep> steps, {
    String? verifyTitle,
  }) async {
    final done = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        fullscreenDialog: true,
        builder: (_) =>
            AppLockPinPage._(steps: steps, verifyTitle: verifyTitle),
      ),
    );
    return done ?? false;
  }

  @override
  State<AppLockPinPage> createState() => _AppLockPinPageState();
}

class _AppLockPinPageState extends State<AppLockPinPage> {
  late AppLockPinStep _step = widget.steps.first;
  late final AppLockProvider _lock = context.read<AppLockProvider>();
  String _pin = '';
  String _newPin = '';
  String? _message;
  bool _isError = false;
  bool _isBusy = false;
  int _errorTick = 0;
  Timer? _errorTimer;

  @override
  void initState() {
    super.initState();
    unawaited(_lock.refreshBiometricKind());
  }

  @override
  void dispose() {
    _errorTimer?.cancel();
    super.dispose();
  }

  void _addDigit(String digit) {
    if (_isBusy || _pin.length >= PinSecret.pinLength) return;
    _errorTimer?.cancel();
    setState(() {
      _pin += digit;
      _isError = false;
      _message = null;
    });
    if (_pin.length == PinSecret.pinLength) unawaited(_submit());
  }

  void _removeDigit() {
    if (_isBusy || _pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  Future<void> _submit() async {
    _isBusy = true;
    await Future<void>.delayed(const Duration(milliseconds: 90));
    if (!mounted) return;
    final pin = _pin;
    switch (_step) {
      case AppLockPinStep.verify:
        final result = await _lock.verifyPin(pin);
        if (!mounted) return;
        if (result == PinCheck.ok) {
          _next();
        } else {
          _fail(
            result == PinCheck.lockedOut
                ? 'Terlalu banyak percobaan. Coba lagi sebentar.'
                : 'PIN salah. Coba lagi.',
          );
        }
      case AppLockPinStep.create:
        if (PinSecret.isEasyToGuess(pin)) {
          _fail('PIN ini mudah ditebak. Pilih angka lain.');
        } else {
          _newPin = pin;
          _next();
        }
      case AppLockPinStep.confirm:
        if (pin != _newPin) {
          _newPin = '';
          _step = AppLockPinStep.create;
          _fail('PIN tidak sama. Buat lagi dari awal.');
        } else {
          await _save(pin);
        }
      case AppLockPinStep.biometric:
        break;
    }
    _isBusy = false;
  }

  Future<void> _save(String pin) async {
    if (_lock.isEnabled) {
      await _lock.changePin(pin);
      if (mounted) Navigator.of(context).pop(true);
      return;
    }
    final uid = context.read<AuthProvider>().user?.uid;
    await _lock.enable(pin, recoveryUid: uid);
    if (!mounted) return;
    if (_lock.biometricKind.isAvailable) {
      setState(() => _step = AppLockPinStep.biometric);
    } else {
      Navigator.of(context).pop(true);
    }
  }

  void _next() {
    final index = widget.steps.indexOf(_step);
    if (index == widget.steps.length - 1) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _pin = '';
      _message = null;
      _step = widget.steps[index + 1];
    });
  }

  void _fail(String message) {
    HapticFeedback.heavyImpact();
    setState(() {
      _pin = '';
      _isError = true;
      _errorTick++;
      _message = message;
    });
    _errorTimer?.cancel();
    _errorTimer = Timer(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => _isError = false);
    });
  }

  Future<void> _verifyWithBiometric() async {
    final result = await _lock.confirmWithBiometric('Pastikan ini kamu');
    if (mounted && result == BiometricResult.success) _next();
  }

  Future<void> _turnOnBiometric() async {
    if (_isBusy) return;
    _isBusy = true;
    final result = await _lock.setBiometricEnabled(true);
    _isBusy = false;
    if (!mounted) return;
    if (result == BiometricResult.success) {
      Navigator.of(context).pop(true);
    } else if (result != BiometricResult.cancelled) {
      SakuToast.warning(
        context,
        title: 'Sensor belum bisa dipakai',
        subtitle: 'PIN-mu tetap aktif. Coba lagi nanti di Kunci Aplikasi.',
      );
    }
  }

  String get _title => switch (_step) {
        AppLockPinStep.verify => widget.verifyTitle ?? 'Masukkan PIN',
        AppLockPinStep.create => _lock.isEnabled ? 'Buat PIN baru' : 'Buat PIN',
        AppLockPinStep.confirm => 'Ketik sekali lagi',
        AppLockPinStep.biometric => '',
      };

  String? get _subtitle => switch (_step) {
        AppLockPinStep.create => '6 angka. Jangan samakan dengan PIN ATM-mu.',
        AppLockPinStep.confirm => 'Supaya tidak salah ketik',
        _ => null,
      };

  /// Pengguna tamu perlu tahu risikonya sebelum membuat PIN, bukan sesudah lupa.
  String? get _guestNote {
    if (_step != AppLockPinStep.create) return null;
    if (context.read<AuthProvider>().isSignedInCloud) return null;
    return 'Di mode tamu, PIN yang terlupa tidak bisa dipulihkan. Masuk ke akun dulu kalau ingin bisa membuat ulang PIN.';
  }

  @override
  Widget build(BuildContext context) {
    final lock = context.watch<AppLockProvider>();
    return Scaffold(
      backgroundColor: SakuColors.canvas,
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                child: IconButton(
                  tooltip: 'Tutup',
                  onPressed: () => Navigator.of(context)
                      .pop(_step == AppLockPinStep.biometric),
                  icon: const Icon(
                    Icons.close_rounded,
                    color: SakuColors.ink,
                  ),
                ),
              ),
            ),
            Expanded(
              child: _step == AppLockPinStep.biometric
                  ? _BiometricOffer(
                      kind: lock.biometricKind,
                      onAccept: _turnOnBiometric,
                      onSkip: () => Navigator.of(context).pop(true),
                    )
                  : PinEntryView(
                      title: _title,
                      subtitle: _subtitle,
                      filled: _pin.length,
                      message: _message ?? _guestNote,
                      isError: _isError,
                      errorTick: _errorTick,
                      mood: _isError ? RupiMood.cautious : RupiMood.happy,
                      onDigit: _addDigit,
                      onBackspace: _removeDigit,
                      onBiometric:
                          _step == AppLockPinStep.verify && lock.canUseBiometric
                              ? _verifyWithBiometric
                              : null,
                      biometricLabel: lock.biometricKind.inSentence,
                      biometricIcon: biometricIconFor(lock.biometricKind),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BiometricOffer extends StatelessWidget {
  const _BiometricOffer({
    required this.kind,
    required this.onAccept,
    required this.onSkip,
  });

  final BiometricKind kind;
  final VoidCallback onAccept;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 0, 28, 24),
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const RupiInteractiveMascot(
                      width: 168,
                      height: 150,
                      mood: RupiMood.celebrating,
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'PIN sudah aktif',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: SakuColors.ink,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Mau buka Rupopi pakai ${kind.inSentence} juga? PIN tetap bisa dipakai kapan saja.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: SakuColors.inkMuted,
                        fontSize: 14,
                        height: 1.45,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          PillButton(
            label: 'Pakai ${kind.inSentence}',
            icon: biometricIconFor(kind),
            expand: true,
            onPressed: onAccept,
          ),
          const SizedBox(height: 10),
          PillButton(
            label: 'Nanti Saja',
            variant: PillButtonVariant.light,
            expand: true,
            onPressed: onSkip,
          ),
        ],
      ),
    );
  }
}
