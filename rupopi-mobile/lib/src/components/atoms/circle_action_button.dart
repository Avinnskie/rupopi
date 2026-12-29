import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';

import 'bouncy_tap.dart';

/// Quick-action tile supporting custom Rupopi IP feature icons ([assetPath])
/// with a tactile squircle frame, or a crisp circular vector button fallback.
class CircleActionButton extends StatelessWidget {
  const CircleActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.assetPath,
    this.highlighted = false,
    this.squircle = false,
    this.accentColor,
    this.size = 56,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final String? assetPath;
  final bool highlighted;
  final bool squircle;
  final Color? accentColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    return BouncyTap(
      onTap: onTap,
      scaleDown: 0.90,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (assetPath != null)
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(size * 0.32),
                boxShadow: [
                  BoxShadow(
                    color: SakuColors.shadow.withValues(alpha: 0.055),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(size * 0.32),
                child: Image.asset(
                  assetPath!,
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.medium,
                ),
              ),
            )
          else
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: highlighted ? SakuColors.lime : SakuColors.surface,
                shape: squircle ? BoxShape.rectangle : BoxShape.circle,
                borderRadius: squircle
                    ? BorderRadius.circular(size * 0.32)
                    : null,
                border: highlighted
                    ? null
                    : Border.all(color: SakuColors.border, width: 1),
                boxShadow: [
                  BoxShadow(
                    color: (highlighted ? SakuColors.rupiShadow : SakuColors.shadow)
                        .withValues(alpha: highlighted ? 0.24 : 0.05),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Icon(
                icon,
                size: 24,
                color: highlighted ? SakuColors.onRupi : SakuColors.ink,
              ),
            ),
          const SizedBox(height: 8),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: SakuColors.ink,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.1,
            ),
          ),
        ],
      ),
    );
  }
}
