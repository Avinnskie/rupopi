import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/sound_feedback_service.dart';

/// Clean, flat minimalist numeric + inline arithmetic keypad for fast
/// transaction entry without heavy visual clutter.
class CalculatorKeypad extends StatelessWidget {
  const CalculatorKeypad({
    super.key,
    required this.onKeyTap,
    required this.onBackspace,
    required this.onClear,
  });

  final ValueChanged<String> onKeyTap;
  final VoidCallback onBackspace;
  final VoidCallback onClear;

  static const _operators = ['+', '−', '×', '÷'];
  static const _rows = [
    ['1', '2', '3'],
    ['4', '5', '6'],
    ['7', '8', '9'],
    ['000', '0', '⌫'],
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: _operators.map((op) {
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3.5),
                child: _KeyButton(
                  label: op,
                  isOperator: true,
                  onTap: () => onKeyTap(op),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 6),
        for (final row in _rows)
          Row(
            children: row.map((key) {
              final isBack = key == '⌫';
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(3.5),
                  child: _KeyButton(
                    label: key,
                    isBackspace: isBack,
                    onTap: isBack ? onBackspace : () => onKeyTap(key),
                    onLongPress: isBack ? onClear : null,
                  ),
                ),
              );
            }).toList(),
          ),
      ],
    );
  }
}

class _KeyButton extends StatelessWidget {
  const _KeyButton({
    required this.label,
    required this.onTap,
    this.onLongPress,
    this.isOperator = false,
    this.isBackspace = false,
  });

  final String label;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool isOperator;
  final bool isBackspace;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(isOperator ? 12 : 14);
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
          height: isOperator ? 34 : 46,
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
                )
              : Text(
                  label,
                  style: TextStyle(
                    color: isOperator ? SakuColors.inkSecondary : SakuColors.ink,
                    fontSize: isOperator ? 17 : 19.5,
                    fontWeight: isOperator ? FontWeight.w700 : FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
        ),
      ),
    );
  }
}
