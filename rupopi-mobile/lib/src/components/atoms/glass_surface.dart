import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';

class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.borderRadius = 24,
    this.blurSigma = 0,
    this.backgroundColor,
    this.borderColor,
    this.showMeshGlow = false,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final double blurSigma;
  final Color? backgroundColor;
  final Color? borderColor;
  final bool showMeshGlow;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    final baseBg = backgroundColor ?? SakuColors.surface;

    final container = Container(
      decoration: BoxDecoration(
        color: baseBg,
        borderRadius: radius,
        border: Border.all(
          color: borderColor ?? SakuColors.border,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF29222E).withValues(alpha: 0.055),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: showMeshGlow
            ? Stack(
                children: [
                  Positioned(
                    top: -40,
                    right: -30,
                    child: IgnorePointer(
                      child: Container(
                        width: 170,
                        height: 170,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              SakuColors.pastelLavender.withValues(alpha: 0.72),
                              SakuColors.pastelLavender.withValues(alpha: 0.0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: -45,
                    right: 25,
                    child: IgnorePointer(
                      child: Container(
                        width: 165,
                        height: 165,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              SakuColors.pastelMint.withValues(alpha: 0.78),
                              SakuColors.pastelMint.withValues(alpha: 0.0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(padding: padding, child: child),
                ],
              )
            : Padding(padding: padding, child: child),
      ),
    );

    if (onTap == null) return container;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: container,
      ),
    );
  }
}
