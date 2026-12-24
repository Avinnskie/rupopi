import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/sound_feedback_service.dart';

/// Papan angka untuk PIN, dengan tombol sidik jari di kiri bawah.
class PinPad extends StatelessWidget {
  const PinPad({
    super.key,
    required this.onDigit,
    required this.onBackspace,
    this.onBiometric,
    this.biometricLabel,
    this.biometricIcon = Icons.fingerprint_rounded,
    this.enabled = true,
    this.rowHeight = 68,
  });

  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final VoidCallback? onBiometric;
  final String? biometricLabel;
  final IconData biometricIcon;
  final bool enabled;
  final double rowHeight;

  @override
  Widget build(BuildContext context) {
    Widget digit(String value) => _PinKey(
          key: ValueKey('pin-$value'),
          label: value,
          height: rowHeight,
          onTap: enabled ? () => onDigit(value) : null,
          child: Text(
            value,
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              color: enabled
                  ? SakuColors.ink
                  : SakuColors.inkMuted.withValues(alpha: 0.45),
              fontSize: 27,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.4,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
        ])
          Row(children: [for (final d in row) Expanded(child: digit(d))]),
        Row(
          children: [
            Expanded(
              child: onBiometric == null
                  ? SizedBox(height: rowHeight)
                  : _PinKey(
                      key: const ValueKey('pin-biometrik'),
                      label: 'Buka dengan ${biometricLabel ?? 'sidik jari'}',
                      height: rowHeight,
                      onTap: onBiometric,
                      child: Icon(
                        biometricIcon,
                        size: 30,
                        color: SakuColors.ink,
                      ),
                    ),
            ),
            Expanded(child: digit('0')),
            Expanded(
              child: _PinKey(
                key: const ValueKey('pin-hapus'),
                label: 'Hapus angka terakhir',
                height: rowHeight,
                onTap: enabled ? onBackspace : null,
                child: Icon(
                  Icons.backspace_outlined,
                  size: 23,
                  color: enabled
                      ? SakuColors.inkSecondary
                      : SakuColors.inkMuted.withValues(alpha: 0.45),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _PinKey extends StatelessWidget {
  const _PinKey({
    super.key,
    required this.label,
    required this.height,
    required this.onTap,
    required this.child,
  });

  final String label;
  final double height;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tap = onTap;
    return Semantics(
      button: true,
      enabled: tap != null,
      label: label,
      excludeSemantics: true,
      onTap: tap,
      child: SizedBox(
        height: height,
        child: Center(
          child: SizedBox.square(
            dimension: height - 4,
            child: Material(
              color: Colors.transparent,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: tap == null
                    ? null
                    : () {
                        SoundFeedbackService.hapticTick();
                        tap();
                      },
                splashColor: SakuColors.limeSoft,
                highlightColor: SakuColors.softSurface,
                child: Center(child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
