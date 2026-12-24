import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';

/// Rounded-square category badge rendering a custom Rupopi IP icon asset when
/// [assetPath] is available, with a pastel vector fallback and an optional tiny
/// wallet color dot in the bottom-right corner.
class CategoryAvatar extends StatelessWidget {
  const CategoryAvatar({
    super.key,
    required this.icon,
    required this.color,
    this.assetPath,
    this.size = 44,
    this.walletDotColor,
    this.onDark = false,
  });

  final IconData icon;
  final Color color;
  final String? assetPath;
  final double size;
  final Color? walletDotColor;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.30);

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (assetPath != null)
            ClipRRect(
              borderRadius: radius,
              child: Image.asset(
                assetPath!,
                width: size,
                height: size,
                fit: BoxFit.cover,
                filterQuality: FilterQuality.medium,
              ),
            )
          else
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.16),
                borderRadius: radius,
              ),
              child: Icon(
                icon,
                size: size * 0.48,
                color: Color.lerp(color, SakuColors.ink, 0.22),
              ),
            ),
          if (walletDotColor != null && assetPath == null)
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                width: 13,
                height: 13,
                decoration: BoxDecoration(
                  color: walletDotColor,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: SakuColors.surface,
                    width: 2.2,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
