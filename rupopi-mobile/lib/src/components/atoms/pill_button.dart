import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';

import 'bouncy_tap.dart';

enum PillButtonVariant { light, darkGlass, accentMint, darkSolid, danger, lime }

/// Unified capsule button enforcing Rupopi's consistent visual hierarchy:
/// - [PillButtonVariant.darkSolid] (default): Primary plum ink CTA (`#29222E`)
/// - [PillButtonVariant.light]: Secondary pure-white hairline CTA (`#FFFFFF`)
/// - [PillButtonVariant.lime]: Rupi yellow accent CTA (`#FFC546`)
/// - [PillButtonVariant.danger]: Destructive red CTA (`#DC2626`)
class PillButton extends StatefulWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = PillButtonVariant.darkSolid,
    this.isLoading = false,
    this.compact = false,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final PillButtonVariant variant;
  final bool isLoading;
  final bool compact;
  final bool expand;

  @override
  State<PillButton> createState() => _PillButtonState();
}

class _PillButtonState extends State<PillButton> {
  bool _isRunning = false;

  /// Ketukan kedua diabaikan selama yang pertama masih menyimpan, supaya satu
  /// catatan tidak tersimpan dua kali.
  Future<void> _press() async {
    if (_isRunning) return;
    final Object? result = (widget.onPressed as Function)();
    if (result is! Future) return;
    _isRunning = true;
    try {
      await result;
    } finally {
      _isRunning = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final PillButton(
      :label,
      :onPressed,
      :icon,
      :variant,
      :isLoading,
      :compact,
      :expand,
    ) = widget;
    final (bg, fg, border) = switch (variant) {
      PillButtonVariant.darkSolid => (
          SakuColors.inkFill,
          Colors.white,
          Colors.transparent,
        ),
      PillButtonVariant.light => (
          SakuColors.surface,
          SakuColors.ink,
          SakuColors.border,
        ),
      PillButtonVariant.darkGlass => (
          SakuColors.softSurface,
          SakuColors.ink,
          SakuColors.border,
        ),
      PillButtonVariant.lime || PillButtonVariant.accentMint => (
          SakuColors.lime,
          SakuColors.onRupi,
          SakuColors.limeDeep.withValues(alpha: 0.25),
        ),
      PillButtonVariant.danger => (
          SakuColors.dangerFill,
          Colors.white,
          Colors.transparent,
        ),
    };

    final enabled = onPressed != null && !isLoading;

    return BouncyTap(
      onTap: enabled ? _press : null,
      scaleDown: compact ? 0.94 : 0.97,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 180),
        opacity: enabled ? 1.0 : 0.55,
        child: Container(
          height: compact ? 36 : 50,
          padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 16),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: border, width: 1),
          ),
          child: Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (isLoading) ...[
                SizedBox(
                  width: 15,
                  height: 15,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: fg,
                  ),
                ),
                const SizedBox(width: 7),
              ] else if (icon != null) ...[
                Icon(icon, size: compact ? 15 : 17, color: fg),
                SizedBox(width: compact ? 5 : 6),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  softWrap: false,
                  style: TextStyle(
                    color: fg,
                    fontSize: compact ? 12 : 14,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
