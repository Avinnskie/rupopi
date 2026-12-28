import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/sound_feedback_service.dart';

/// Papan angka 4 x 4 dengan tombol hitung di kolom kanan, seperti kalkulator
/// di HP. Tahan tombol hapus untuk mengosongkan semuanya.
class CalculatorKeypad extends StatelessWidget {
  const CalculatorKeypad({
    super.key,
    required this.onKeyTap,
    required this.onBackspace,
    required this.onClear,
    this.keyHeight = 48,
  });

  final ValueChanged<String> onKeyTap;
  final VoidCallback onBackspace;
  final VoidCallback onClear;
  final double keyHeight;

  static const _backspace = '⌫';
  static const _operators = {'+', '−', '×', '÷'};
  static const _rows = [
    ['1', '2', '3', '÷'],
    ['4', '5', '6', '×'],
    ['7', '8', '9', '−'],
    ['000', '0', _backspace, '+'],
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final row in _rows)
          Row(
            children: [
              for (final key in row)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: _KeyButton(
                      label: key,
                      height: keyHeight,
                      isOperator: _operators.contains(key),
                      isBackspace: key == _backspace,
                      onTap: key == _backspace
                          ? onBackspace
                          : () => onKeyTap(key),
                      onLongPress: key == _backspace ? onClear : null,
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _KeyButton extends StatelessWidget {
  const _KeyButton({
    required this.label,
    required this.height,
    required this.onTap,
    this.onLongPress,
    this.isOperator = false,
    this.isBackspace = false,
  });

  final String label;
  final double height;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool isOperator;
  final bool isBackspace;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(16);
    return Material(
      color: isOperator ? SakuColors.softSurface : SakuColors.subtleSurface,
      borderRadius: radius,
      child: InkWell(
        onTap: () {
          SoundFeedbackService.hapticTick();
          onTap();
        },
        onLongPress: onLongPress,
        borderRadius: radius,
        child: Container(
          height: height,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(
              color: isOperator
                  ? Colors.transparent
                  : SakuColors.border.withValues(alpha: 0.7),
              width: 0.8,
            ),
          ),
          child: isBackspace
              ? const Icon(
                  Icons.backspace_outlined,
                  size: 19,
                  color: SakuColors.inkSecondary,
                  semanticLabel: 'Hapus satu angka',
                )
              : Text(
                  label,
                  style: TextStyle(
                    color: isOperator ? SakuColors.inkSecondary : SakuColors.ink,
                    fontSize: 20,
                    fontWeight: isOperator ? FontWeight.w700 : FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
        ),
      ),
    );
  }
}
