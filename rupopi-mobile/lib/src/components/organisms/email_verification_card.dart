import 'dart:async';

import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';

import '../atoms/index.dart';

/// Mengajak memverifikasi email dalam dua langkah: kirim tautan, lalu cek.
///
/// Setelah tautannya dikirim, statusnya dicek sendiri begitu kamu kembali dari
/// aplikasi email.
class EmailVerificationCard extends StatefulWidget {
  const EmailVerificationCard({
    super.key,
    required this.email,
    required this.onSend,
    required this.onCheck,
  });

  final String email;

  /// Mengirim tautan. `true` kalau berhasil.
  final Future<bool> Function() onSend;

  /// Memeriksa status. [isQuiet] berarti diperiksa otomatis, jadi tidak perlu
  /// memberi tahu kalau ternyata belum.
  final Future<void> Function({required bool isQuiet}) onCheck;

  static const resendDelay = Duration(seconds: 45);

  @override
  State<EmailVerificationCard> createState() => _EmailVerificationCardState();
}

class _EmailVerificationCardState extends State<EmailVerificationCard>
    with WidgetsBindingObserver {
  bool _isSent = false;
  bool _isBusy = false;
  bool _canResend = true;
  Timer? _resendTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _resendTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _isSent && !_isBusy) {
      unawaited(_check(isQuiet: true));
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _send() => _run(() async {
    final sent = await widget.onSend();
    if (!mounted || !sent) return;
    _resendTimer?.cancel();
    _resendTimer = Timer(EmailVerificationCard.resendDelay, () {
      if (mounted) setState(() => _canResend = true);
    });
    setState(() {
      _isSent = true;
      _canResend = false;
    });
  });

  Future<void> _check({bool isQuiet = false}) =>
      _run(() => widget.onCheck(isQuiet: isQuiet));

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 16),
      decoration: BoxDecoration(
        color: SakuColors.subtleSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: SakuColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _isSent ? 'Cek kotak masukmu' : 'Email belum diverifikasi',
            style: const TextStyle(
              color: SakuColors.ink,
              fontSize: 15,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _isSent
                ? 'Buka tautan yang dikirim ke ${widget.email}, lalu kembali ke sini.'
                : 'Kirim tautan ke ${widget.email} untuk memastikan email ini milikmu.',
            style: const TextStyle(
              color: SakuColors.inkMuted,
              fontSize: 13.5,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              PillButton(
                label: _isSent ? 'Sudah kubuka' : 'Kirim Tautan',
                isLoading: _isBusy,
                onPressed: _isSent ? _check : _send,
              ),
              if (_isSent)
                TextButton(
                  onPressed: _canResend && !_isBusy ? _send : null,
                  style: TextButton.styleFrom(
                    foregroundColor: SakuColors.inkSecondary,
                    minimumSize: const Size(44, 48),
                  ),
                  child: const Text(
                    'Kirim ulang',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
