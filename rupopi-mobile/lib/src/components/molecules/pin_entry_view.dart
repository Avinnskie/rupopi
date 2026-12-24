import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/pin_secret.dart';

import '../atoms/index.dart';
import 'pin_pad.dart';

/// Tampilan isian PIN yang dipakai layar kunci dan halaman pembuatan PIN.
/// Rupi menutup mata selama angka diketik.
class PinEntryView extends StatelessWidget {
  const PinEntryView({
    super.key,
    required this.title,
    required this.filled,
    required this.onDigit,
    required this.onBackspace,
    this.subtitle,
    this.message,
    this.isError = false,
    this.errorTick = 0,
    this.enabled = true,
    this.mood = RupiMood.happy,
    this.onBiometric,
    this.biometricLabel,
    this.biometricIcon = Icons.fingerprint_rounded,
    this.footer,
  });

  final String title;
  final String? subtitle;

  /// Pesan di bawah titik. Tempatnya selalu disediakan, jadi papan angka tidak
  /// bergeser saat pesan muncul.
  final String? message;
  final bool isError;
  final int errorTick;
  final int filled;
  final bool enabled;
  final RupiMood mood;
  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final VoidCallback? onBiometric;
  final String? biometricLabel;
  final IconData biometricIcon;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.25,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isShort = constraints.maxHeight < 560;
          final rowHeight =
              (constraints.maxHeight * 0.105).clamp(54.0, 78.0).toDouble();
          final mascotHeight =
              math.min(132.0, constraints.maxHeight * 0.17).toDouble();

          final content = Column(
            mainAxisSize: isShort ? MainAxisSize.min : MainAxisSize.max,
            children: [
              // Rupi mengalah lebih dulu: kalau tempatnya sempit, ia mengecil
              // supaya papan angka tetap utuh.
              if (!isShort) ...[
                Expanded(
                  flex: 6,
                  child: Align(
                    alignment: const Alignment(0, 0.7),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: RupiInteractiveMascot(
                        width: mascotHeight * 1.12,
                        height: mascotHeight,
                        mood: mood,
                        isShy: filled > 0 && !isError,
                        enableSound: false,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: SakuColors.ink,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 6),
                Text(
                  subtitle!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: SakuColors.inkMuted,
                    fontSize: 13.5,
                    height: 1.4,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
              const SizedBox(height: 24),
              PinDots(
                length: PinSecret.pinLength,
                filled: filled,
                isError: isError,
                errorTick: errorTick,
              ),
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 40),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    message ?? '',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: isError
                          ? SakuColors.danger
                          : SakuColors.inkSecondary,
                      fontSize: 13,
                      height: 1.4,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              if (!isShort) const Spacer(),
              PinPad(
                onDigit: onDigit,
                onBackspace: onBackspace,
                onBiometric: onBiometric,
                biometricLabel: biometricLabel,
                biometricIcon: biometricIcon,
                enabled: enabled,
                rowHeight: rowHeight,
              ),
              SizedBox(height: 52, child: Center(child: footer)),
            ],
          );

          final padded = Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: content,
              ),
            ),
          );
          return isShort ? SingleChildScrollView(child: padded) : padded;
        },
      ),
    );
  }
}
