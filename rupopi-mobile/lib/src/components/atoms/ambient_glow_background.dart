import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';

/// Pure-white page canvas wrapper keeping a clean, minimalist backdrop across
/// all Rupopi screens.
class AmbientGlowBackground extends StatelessWidget {
  const AmbientGlowBackground({
    super.key,
    required this.child,
    this.glowPrimary = SakuColors.pastelMint,
    this.glowSecondary = SakuColors.pastelLavender,
    this.glowAccent = SakuColors.limeSoft,
  });

  final Widget child;
  final Color glowPrimary;
  final Color glowSecondary;
  final Color glowAccent;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: SakuColors.canvas,
      child: SizedBox.expand(child: child),
    );
  }
}
