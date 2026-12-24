import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';

import '../atoms/index.dart';

class MetricPillCard extends StatelessWidget {
  const MetricPillCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.accentColor,
    this.assetPath,
    this.onDark = true,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color accentColor;
  final String? assetPath;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final child = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (assetPath != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.asset(
                  assetPath!,
                  width: 24,
                  height: 24,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.medium,
                ),
              )
            else
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  icon,
                  size: 13.5,
                  color: Color.lerp(accentColor, SakuColors.ink, 0.2),
                ),
              ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: SakuColors.inkMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: SakuColors.ink,
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );

    if (onDark) {
      return GlassSurface(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 12),
        borderRadius: 18,
        child: child,
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 12),
      decoration: BoxDecoration(
        color: SakuColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: SakuColors.border),
      ),
      child: child,
    );
  }
}
