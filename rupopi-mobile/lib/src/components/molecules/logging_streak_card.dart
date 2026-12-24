import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/finance_planner_engine.dart';

import '../atoms/index.dart';

/// Expressive daily financial logging streak card inspired by Duolingo/LikeLingo
/// widgets, tailored natively to Rupopi with 4 dynamic mood themes and an
/// interactive peeking Rupi mascot:
/// - `onFire`: radiant orange-amber comet card with proud/starry Rupi
/// - `atRisk`: deep espresso-crimson warning card with panicked Rupi & `!` flame
/// - `freshStart`: electric purple motivation card with winking Rupi
/// - `broken`: sky-blue desert recovery card with sleepy Rupi & `!` flame
class LoggingStreakCard extends StatelessWidget {
  const LoggingStreakCard({
    super.key,
    required this.streak,
    this.onTap,
    this.previewStatusOverride,
    this.interactiveMascot = true,
  });

  final LoggingStreakSummary streak;
  final VoidCallback? onTap;

  /// Optional override used inside `StreakDetailSheet` so users can interactively
  /// preview all 4 streak mood states while keeping their real status intact.
  final LoggingStreakStatus? previewStatusOverride;

  final bool interactiveMascot;

  @override
  Widget build(BuildContext context) {
    final effectiveStatus = previewStatusOverride ?? streak.status;
    final theme = _StreakCardTheme.fromStatus(
      status: effectiveStatus,
      streakDays: streak.currentStreakDays,
    );

    final int displayDays = previewStatusOverride == null
        ? streak.currentStreakDays
        : switch (previewStatusOverride!) {
            LoggingStreakStatus.onFire =>
              streak.currentStreakDays > 0 ? streak.currentStreakDays : 14,
            LoggingStreakStatus.atRisk =>
              streak.currentStreakDays > 0 ? streak.currentStreakDays : 7,
            LoggingStreakStatus.freshStart => 0,
            LoggingStreakStatus.broken => 0,
          };

    final String displayTagline = previewStatusOverride == null
        ? streak.tagline
        : switch (previewStatusOverride!) {
            LoggingStreakStatus.onFire =>
              'Rupi melesat! Keuanganmu super rapi!',
            LoggingStreakStatus.atRisk =>
              'Waduh! Catat hari ini biar streak aman!',
            LoggingStreakStatus.freshStart =>
              'Yuk mulai rekor catat pertamamu!',
            LoggingStreakStatus.broken =>
              streak.longestStreakDays > 1
                  ? 'Rupi kangen! Rekor terbaikmu ${streak.longestStreakDays} hari'
                  : 'Tolong Rupi, yuk catat lagi hari ini!',
          };

    final List<StreakDayStatus> displayDaysStrip = previewStatusOverride == null
        ? streak.recentDays
        : List<StreakDayStatus>.generate(streak.recentDays.length, (i) {
            final d = streak.recentDays[i];
            final completed = switch (previewStatusOverride!) {
              LoggingStreakStatus.onFire => true,
              LoggingStreakStatus.atRisk => i < streak.recentDays.length - 1,
              LoggingStreakStatus.freshStart => false,
              LoggingStreakStatus.broken => i == 0,
            };
            return StreakDayStatus(
              date: d.date,
              shortLabel: d.shortLabel,
              isCompleted: completed,
              isToday: d.isToday,
            );
          });

    return Container(
      height: 164,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: theme.shadowColor.withValues(alpha: 0.24),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            // Layer 0: Rich thematic gradient + custom vector atmosphere
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onTap,
                child: DecoratedBox(
                  decoration: BoxDecoration(gradient: theme.backgroundGradient),
                  child: CustomPaint(
                    painter: _StreakBackdropPainter(status: effectiveStatus),
                  ),
                ),
              ),
            ),

            // Layer 1: Left text & 5-day connected checkmark strip
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 118, 15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Top Flame + Day Count
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          _StreakFlameBadge(
                            outerColor: theme.flameOuterColor,
                            innerColor: theme.flameInnerColor,
                            showWarningBadge: theme.showWarningBadge,
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                '$displayDays Hari',
                                maxLines: 1,
                                style: TextStyle(
                                  color: theme.titleColor,
                                  fontSize: 25,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -0.7,
                                  height: 1.05,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),

                      // Playful witty tagline
                      Text(
                        displayTagline,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: theme.subtitleColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          height: 1.25,
                        ),
                      ),
                      const Spacer(),

                      // Signature 5-day connected checkmark pill strip
                      _StreakDaysTracker(
                        days: displayDaysStrip,
                        theme: theme,
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Layer 2: Interactive peeking Rupi mascot on the right
            Positioned(
              right: theme.mascotRight,
              bottom: theme.mascotBottom,
              child: Transform.rotate(
                angle: theme.mascotAngle,
                child: RupiInteractiveMascot(
                  width: theme.mascotWidth,
                  height: theme.mascotHeight,
                  mood: theme.mascotMood,
                  isStarry: theme.mascotStarry,
                  interactive: interactiveMascot,
                  enableAutoBlink: true,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StreakCardTheme {
  const _StreakCardTheme({
    required this.backgroundGradient,
    required this.shadowColor,
    required this.flameOuterColor,
    required this.flameInnerColor,
    required this.showWarningBadge,
    required this.titleColor,
    required this.subtitleColor,
    required this.dayLabelColor,
    required this.checkCircleBg,
    required this.checkIconColor,
    required this.pendingCircleBg,
    required this.todayRingColor,
    required this.connectorColor,
    required this.mascotMood,
    required this.mascotStarry,
    required this.mascotAngle,
    required this.mascotRight,
    required this.mascotBottom,
    required this.mascotWidth,
    required this.mascotHeight,
  });

  final Gradient backgroundGradient;
  final Color shadowColor;
  final Color flameOuterColor;
  final Color flameInnerColor;
  final bool showWarningBadge;
  final Color titleColor;
  final Color subtitleColor;
  final Color dayLabelColor;
  final Color checkCircleBg;
  final Color checkIconColor;
  final Color pendingCircleBg;
  final Color todayRingColor;
  final Color connectorColor;
  final RupiMood mascotMood;
  final bool mascotStarry;
  final double mascotAngle;
  final double mascotRight;
  final double mascotBottom;
  final double mascotWidth;
  final double mascotHeight;

  factory _StreakCardTheme.fromStatus({
    required LoggingStreakStatus status,
    required int streakDays,
  }) {
    return switch (status) {
      LoggingStreakStatus.onFire => _StreakCardTheme(
          backgroundGradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFFFF6D00),
              Color(0xFFFF8F00),
              Color(0xFFFF7A00),
            ],
          ),
          shadowColor: const Color(0xFFFF7A00),
          flameOuterColor: const Color(0xFFFFE066),
          flameInnerColor: const Color(0xFFFFF6CC),
          showWarningBadge: false,
          titleColor: Colors.white,
          subtitleColor: const Color(0xFFFFE9CC),
          dayLabelColor: const Color(0xFFFFECCE),
          checkCircleBg: Colors.white,
          checkIconColor: const Color(0xFFFF7A00),
          pendingCircleBg: Colors.white.withValues(alpha: 0.34),
          todayRingColor: Colors.white.withValues(alpha: 0.8),
          connectorColor: Colors.white.withValues(alpha: 0.28),
          mascotMood:
              streakDays >= 7 ? RupiMood.proud : RupiMood.celebrating,
          mascotStarry: streakDays < 7,
          mascotAngle: -0.15,
          mascotRight: -4,
          mascotBottom: 4,
          mascotWidth: 118,
          mascotHeight: 104,
        ),
      LoggingStreakStatus.atRisk => _StreakCardTheme(
          backgroundGradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF4F1610),
              Color(0xFF7B2117),
              Color(0xFFA92F1E),
            ],
          ),
          shadowColor: const Color(0xFF6B1A12),
          flameOuterColor: const Color(0xFFFF7D6B),
          flameInnerColor: const Color(0xFF5D1912),
          showWarningBadge: true,
          titleColor: const Color(0xFFFF9B8D),
          subtitleColor: const Color(0xFFE7B6AC),
          dayLabelColor: const Color(0xFFE4B0A5),
          checkCircleBg: const Color(0xFFFFDAD3),
          checkIconColor: const Color(0xFF9C2518),
          pendingCircleBg: const Color(0x55FF8E7B),
          todayRingColor: const Color(0xCCFFB1A3),
          connectorColor: const Color(0x38FF9F8F),
          mascotMood: RupiMood.cautious,
          mascotStarry: false,
          mascotAngle: 0.08,
          mascotRight: -10,
          mascotBottom: -8,
          mascotWidth: 128,
          mascotHeight: 114,
        ),
      LoggingStreakStatus.freshStart => _StreakCardTheme(
          backgroundGradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF8348F6),
              Color(0xFF9F66FF),
              Color(0xFF743CE8),
            ],
          ),
          shadowColor: const Color(0xFF7C3AED),
          flameOuterColor: Colors.white,
          flameInnerColor: const Color(0xFF9357FA),
          showWarningBadge: false,
          titleColor: Colors.white,
          subtitleColor: const Color(0xFFEBD9FF),
          dayLabelColor: const Color(0xFFEBDCFF),
          checkCircleBg: Colors.white,
          checkIconColor: const Color(0xFF7C3AED),
          pendingCircleBg: Colors.white.withValues(alpha: 0.28),
          todayRingColor: Colors.white.withValues(alpha: 0.85),
          connectorColor: Colors.white.withValues(alpha: 0.22),
          mascotMood: RupiMood.wink,
          mascotStarry: false,
          mascotAngle: -0.07,
          mascotRight: -6,
          mascotBottom: -6,
          mascotWidth: 122,
          mascotHeight: 108,
        ),
      LoggingStreakStatus.broken => _StreakCardTheme(
          backgroundGradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF2B82D9),
              Color(0xFF53A4F0),
              Color(0xFF83C3FF),
            ],
          ),
          shadowColor: const Color(0xFF2B82D9),
          flameOuterColor: Colors.white,
          flameInnerColor: const Color(0xFF3E93E6),
          showWarningBadge: true,
          titleColor: Colors.white,
          subtitleColor: const Color(0xFFE6F3FF),
          dayLabelColor: const Color(0xFFEAF5FF),
          checkCircleBg: Colors.white,
          checkIconColor: const Color(0xFF2B82D9),
          pendingCircleBg: Colors.white.withValues(alpha: 0.34),
          todayRingColor: Colors.white.withValues(alpha: 0.85),
          connectorColor: Colors.white.withValues(alpha: 0.24),
          mascotMood: RupiMood.sleepy,
          mascotStarry: false,
          mascotAngle: 0.11,
          mascotRight: -6,
          mascotBottom: -6,
          mascotWidth: 120,
          mascotHeight: 106,
        ),
    };
  }
}

class _StreakDaysTracker extends StatelessWidget {
  const _StreakDaysTracker({
    required this.days,
    required this.theme,
  });

  final List<StreakDayStatus> days;
  final _StreakCardTheme theme;

  @override
  Widget build(BuildContext context) {
    if (days.isEmpty) return const SizedBox.shrink();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Day labels row
        Row(
          children: days.map((day) {
            return Expanded(
              child: Text(
                day.shortLabel,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: day.isToday
                      ? Colors.white
                      : theme.dayLabelColor.withValues(alpha: 0.9),
                  fontSize: 10.5,
                  fontWeight: day.isToday ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 5),

        // Connected pill bridge + status circles
        SizedBox(
          height: 25,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned(
                left: 12,
                right: 12,
                child: Container(
                  height: 8,
                  decoration: BoxDecoration(
                    color: theme.connectorColor,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              Row(
                children: days.map((day) {
                  return Expanded(
                    child: Center(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: day.isCompleted
                              ? theme.checkCircleBg
                              : theme.pendingCircleBg,
                          shape: BoxShape.circle,
                          border: !day.isCompleted && day.isToday
                              ? Border.all(
                                  color: theme.todayRingColor,
                                  width: 1.7,
                                )
                              : null,
                        ),
                        child: day.isCompleted
                            ? Icon(
                                Icons.check_rounded,
                                size: 15,
                                color: theme.checkIconColor,
                              )
                            : null,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Crisp custom-painted teardrop flame badge with optional crimson `!` warning
/// dot at bottom-right (matching the reference warning streak widgets).
class _StreakFlameBadge extends StatelessWidget {
  const _StreakFlameBadge({
    required this.outerColor,
    required this.innerColor,
    required this.showWarningBadge,
  });

  final Color outerColor;
  final Color innerColor;
  final bool showWarningBadge;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 24,
      height: 26,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          CustomPaint(
            size: const Size(22, 25),
            painter: _FlamePainter(
              outerColor: outerColor,
              innerColor: innerColor,
            ),
          ),
          if (showWarningBadge)
            Positioned(
              right: -1,
              bottom: 0,
              child: Container(
                width: 12,
                height: 12,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFFDC2626),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.9),
                    width: 1.2,
                  ),
                ),
                child: const Text(
                  '!',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 8,
                    fontWeight: FontWeight.w900,
                    height: 1.0,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FlamePainter extends CustomPainter {
  const _FlamePainter({
    required this.outerColor,
    required this.innerColor,
  });

  final Color outerColor;
  final Color innerColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final outer = Path()
      ..moveTo(w * 0.52, h * 0.04)
      ..cubicTo(w * 0.62, h * 0.24, w * 0.94, h * 0.42, w * 0.92, h * 0.66)
      ..cubicTo(w * 0.90, h * 0.87, w * 0.72, h * 0.98, w * 0.50, h * 0.98)
      ..cubicTo(w * 0.26, h * 0.98, w * 0.08, h * 0.85, w * 0.08, h * 0.64)
      ..cubicTo(w * 0.08, h * 0.46, w * 0.22, h * 0.34, w * 0.27, h * 0.24)
      ..cubicTo(w * 0.30, h * 0.34, w * 0.36, h * 0.38, w * 0.38, h * 0.32)
      ..cubicTo(w * 0.40, h * 0.20, w * 0.45, h * 0.11, w * 0.52, h * 0.04)
      ..close();
    canvas.drawPath(outer, Paint()..color = outerColor);

    final inner = Path()
      ..moveTo(w * 0.50, h * 0.48)
      ..cubicTo(w * 0.60, h * 0.60, w * 0.69, h * 0.68, w * 0.68, h * 0.78)
      ..cubicTo(w * 0.67, h * 0.89, w * 0.59, h * 0.94, w * 0.50, h * 0.94)
      ..cubicTo(w * 0.40, h * 0.94, w * 0.32, h * 0.88, w * 0.32, h * 0.78)
      ..cubicTo(w * 0.32, h * 0.67, w * 0.41, h * 0.58, w * 0.50, h * 0.48)
      ..close();
    canvas.drawPath(inner, Paint()..color = innerColor);
  }

  @override
  bool shouldRepaint(covariant _FlamePainter oldDelegate) =>
      oldDelegate.outerColor != outerColor ||
      oldDelegate.innerColor != innerColor;
}

/// Custom atmospheric background accents matched to each of the 4 reference
/// card moods (comet fireball, crimson spotlight, sparkle droplets, desert dune).
class _StreakBackdropPainter extends CustomPainter {
  const _StreakBackdropPainter({required this.status});

  final LoggingStreakStatus status;

  @override
  void paint(Canvas canvas, Size size) {
    switch (status) {
      case LoggingStreakStatus.onFire:
        // Sweeping golden comet/flame trail behind Rupi (like the orange meteor card)
        final glowCenter = Offset(size.width * 0.83, size.height * 0.58);
        canvas.drawCircle(
          glowCenter,
          size.height * 0.62,
          Paint()
            ..shader = RadialGradient(
              colors: [
                const Color(0xFFFFEA61).withValues(alpha: 0.45),
                const Color(0xFFFFB703).withValues(alpha: 0.14),
                Colors.transparent,
              ],
            ).createShader(
              Rect.fromCircle(center: glowCenter, radius: size.height * 0.62),
            ),
        );

        canvas.save();
        canvas.translate(size.width * 0.84, size.height * 0.60);
        canvas.rotate(-0.42);
        final cometOuter = Path()
          ..moveTo(0, -68)
          ..cubicTo(48, -22, 54, 46, 0, 56)
          ..cubicTo(-54, 46, -48, -22, 0, -68)
          ..close();
        canvas.drawPath(
          cometOuter,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFF9F1C), Color(0xFFFFE14D)],
            ).createShader(const Rect.fromLTWH(-54, -68, 108, 124)),
        );

        final cometInner = Path()
          ..moveTo(0, -48)
          ..cubicTo(34, -12, 38, 34, 0, 42)
          ..cubicTo(-38, 34, -34, -12, 0, -48)
          ..close();
        canvas.drawPath(
          cometInner,
          Paint()..color = const Color(0xFFFFF394).withValues(alpha: 0.68),
        );
        canvas.restore();
        break;

      case LoggingStreakStatus.atRisk:
        // Warm glowing crimson-orange alert spotlight + cartoon panic sweat arcs
        final alertGlow = Offset(size.width * 0.66, size.height * 0.92);
        canvas.drawCircle(
          alertGlow,
          size.height * 0.82,
          Paint()
            ..shader = RadialGradient(
              colors: [
                const Color(0xFFFF5938).withValues(alpha: 0.42),
                const Color(0xFFB82B19).withValues(alpha: 0.08),
                Colors.transparent,
              ],
            ).createShader(
              Rect.fromCircle(center: alertGlow, radius: size.height * 0.82),
            ),
        );

        // Two subtle panic sweat drops floating above Rupi
        final dropPaint = Paint()
          ..color = const Color(0xFFFFD8D0).withValues(alpha: 0.65);
        _drawSweatDrop(
          canvas,
          Offset(size.width - 114, 34),
          4.5,
          -0.45,
          dropPaint,
        );
        _drawSweatDrop(
          canvas,
          Offset(size.width - 28, 26),
          4.0,
          0.4,
          dropPaint,
        );
        break;

      case LoggingStreakStatus.freshStart:
        // Luminous lilac halo + playful effort droplets around Rupi
        final auraCenter = Offset(size.width * 0.84, size.height * 0.64);
        canvas.drawCircle(
          auraCenter,
          size.height * 0.56,
          Paint()
            ..shader = RadialGradient(
              colors: [
                Colors.white.withValues(alpha: 0.28),
                Colors.white.withValues(alpha: 0.05),
                Colors.transparent,
              ],
            ).createShader(
              Rect.fromCircle(center: auraCenter, radius: size.height * 0.56),
            ),
        );

        final dotPaint = Paint()..color = Colors.white.withValues(alpha: 0.78);
        _drawSweatDrop(
          canvas,
          Offset(size.width - 108, 38),
          4.2,
          -0.55,
          dotPaint,
        );
        _drawSweatDrop(
          canvas,
          Offset(size.width - 24, 32),
          4.2,
          0.55,
          dotPaint,
        );
        canvas.drawCircle(
          Offset(size.width - 66, 22),
          2.8,
          Paint()..color = Colors.white.withValues(alpha: 0.65),
        );
        break;

      case LoggingStreakStatus.broken:
        // Soft curved warm terracotta/sand dunes at bottom-right (desert nod)
        final backDune = Path()
          ..moveTo(size.width * 0.42, size.height)
          ..quadraticBezierTo(
            size.width * 0.66,
            size.height * 0.62,
            size.width * 0.86,
            size.height * 0.76,
          )
          ..quadraticBezierTo(
            size.width * 0.96,
            size.height * 0.82,
            size.width,
            size.height * 0.72,
          )
          ..lineTo(size.width, size.height)
          ..close();
        canvas.drawPath(
          backDune,
          Paint()..color = const Color(0xFFB86228).withValues(alpha: 0.75),
        );

        final frontDune = Path()
          ..moveTo(size.width * 0.54, size.height)
          ..quadraticBezierTo(
            size.width * 0.78,
            size.height * 0.74,
            size.width,
            size.height * 0.84,
          )
          ..lineTo(size.width, size.height)
          ..close();
        canvas.drawPath(
          frontDune,
          Paint()..color = const Color(0xFF964918).withValues(alpha: 0.88),
        );
        break;
    }
  }

  void _drawSweatDrop(
    Canvas canvas,
    Offset center,
    double radius,
    double angle,
    Paint paint,
  ) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    final drop = Path()
      ..moveTo(0, -radius * 1.45)
      ..quadraticBezierTo(radius * 1.15, 0, 0, radius)
      ..quadraticBezierTo(-radius * 1.15, 0, 0, -radius * 1.45)
      ..close();
    canvas.drawPath(drop, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _StreakBackdropPainter oldDelegate) =>
      oldDelegate.status != status;
}
