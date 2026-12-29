import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';

/// Animated split-weight hero balance display that smoothly rolls between
/// values whenever income, expenses, or savings are recorded.
class HeroBalanceText extends StatelessWidget {
  const HeroBalanceText({
    super.key,
    required this.amount,
    this.fontSize = 36,
    this.obscured = false,
    this.onDark = false,
    this.uniformWeight = false,
  });

  final double amount;
  final double fontSize;
  final bool obscured;
  final bool onDark;
  final bool uniformWeight;

  @override
  Widget build(BuildContext context) {
    final majorColor = onDark ? Colors.white : SakuColors.ink;
    final minorColor = onDark ? Colors.white60 : SakuColors.inkMuted;

    if (obscured) {
      return Text(
        SakuFormatters.hiddenRupiah,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          color: majorColor,
          letterSpacing: -1.1,
          height: uniformWeight ? 1.08 : null,
        ),
      );
    }

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: amount),
      duration: const Duration(milliseconds: 520),
      curve: Curves.easeOutCubic,
      builder: (_, animatedValue, _) {
        if (uniformWeight) {
          return FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              SakuFormatters.rupiah(animatedValue),
              maxLines: 1,
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w800,
                color: majorColor,
                letterSpacing: -1.1,
                height: 1.08,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          );
        }
        final parts = SakuFormatters.splitHeroRupiah(animatedValue);
        return RichText(
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          text: TextSpan(
            children: [
              TextSpan(
                text: parts.major,
                style: TextStyle(
                  fontSize: fontSize,
                  fontWeight: FontWeight.w800,
                  color: majorColor,
                  letterSpacing: -1.2,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              TextSpan(
                text: parts.minor,
                style: TextStyle(
                  fontSize: fontSize * 0.72,
                  fontWeight: FontWeight.w600,
                  color: minorColor,
                  letterSpacing: -0.4,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class SignedCurrencyText extends StatelessWidget {
  const SignedCurrencyText({
    super.key,
    required this.amount,
    required this.isPositive,
    this.onDark = false,
    this.fontSize = 15,
    this.neutralColor,
  });

  final double amount;
  final bool isPositive;
  final bool onDark;
  final double fontSize;
  final Color? neutralColor;

  @override
  Widget build(BuildContext context) {
    final color = isPositive
        ? SakuColors.positive
        : (neutralColor ?? (onDark ? Colors.white : SakuColors.ink));

    return Text(
      SakuFormatters.rupiah(amount, withSign: true, isPositive: isPositive),
      style: TextStyle(
        color: color,
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}
