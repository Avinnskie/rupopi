import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/rupopi_assets.dart';

import '../atoms/index.dart';

/// Playful pure-white living sticker cloud inspired by Family Wallet's iconic
/// onboarding entrance:
/// 1. `0.0s - 0.58s`: 3 golden coins tumble cleanly across the pure-white canvas.
/// 2. `0.42s - 1.25s`: Radial spring-pop bloom (`easeOutBack`) revealing Rupi in
///    the center surrounded by real Rupopi Figma IP characters & flat charms,
///    peeking organically off the left/right edges.
/// 3. Continuous 60fps floating drift + direct interactivity: tapping any sticker
///    bounces it & turns Rupi's gaze toward it; dragging your finger ripples
///    nearby stickers and makes Rupi track your finger live!
class OnboardingStickerCloud extends StatefulWidget {
  const OnboardingStickerCloud({
    super.key,
    required this.entranceProgress,
    this.mascotController,
    this.onStickerPoke,
  });

  /// Driven by the parent's entrance `AnimationController` (`0.0` .. `1.0`).
  final double entranceProgress;

  /// Optional controller to coordinate Rupi jumps & gaze shifts.
  final RupiMascotController? mascotController;

  /// Optional callback when a user pokes a floating sticker.
  final VoidCallback? onStickerPoke;

  @override
  State<OnboardingStickerCloud> createState() => _OnboardingStickerCloudState();
}

enum _CharmKind {
  heart,
  coin,
  shield,
  lock,
  flower,
  rocket,
  sparkleGold,
  sparkleBlue,
  dotBlue,
  dotGreen,
  dotCoral,
}

class _FloatingStickerSpec {
  const _FloatingStickerSpec({
    required this.id,
    required this.fx,
    required this.fy,
    required this.size,
    required this.baseAngle,
    required this.phaseOffset,
    required this.driftAmp,
    required this.popDelay,
    this.assetPath,
    this.charm,
    this.isCircular = false,
  });

  final String id;
  final double fx; // Normalized x fraction (-0.06 .. 1.06 for playful edge peek)
  final double fy; // Normalized y fraction (0.04 .. 0.92)
  final double size;
  final double baseAngle;
  final double phaseOffset;
  final double driftAmp;
  final double popDelay; // 0.36 .. 0.66 within entrance timeline
  final String? assetPath;
  final _CharmKind? charm;
  final bool isCircular;
}

class _OnboardingStickerCloudState extends State<OnboardingStickerCloud>
    with SingleTickerProviderStateMixin {
  late final AnimationController _floatCtrl;
  Offset? _dragPosition;
  String? _bouncedStickerId;
  int _bounceEpoch = 0;

  // Carefully art-directed Family-Wallet-style cloud layout around center Rupi
  // (center zone fx 0.32..0.68, fy 0.50..0.90 kept open for hero Rupi!)
  static const List<_FloatingStickerSpec> _specs = [
    // Left-edge peeking IP characters (like the green & blue characters in reference)
    _FloatingStickerSpec(
      id: 'ip_isi_saldo',
      fx: 0.04,
      fy: 0.44,
      size: 68,
      baseAngle: -0.14,
      phaseOffset: 0.2,
      driftAmp: 5.5,
      popDelay: 0.46,
      assetPath: RupopiAssets.featIsiSaldo,
      isCircular: true,
    ),
    _FloatingStickerSpec(
      id: 'ip_dompet',
      fx: 0.01,
      fy: 0.71,
      size: 52,
      baseAngle: 0.12,
      phaseOffset: 1.4,
      driftAmp: 4.5,
      popDelay: 0.54,
      assetPath: RupopiAssets.featDompet,
    ),

    // Right-edge peeking IP characters (like the smiling yellow character in reference)
    _FloatingStickerSpec(
      id: 'ip_nabung',
      fx: 0.95,
      fy: 0.48,
      size: 68,
      baseAngle: 0.15,
      phaseOffset: 0.8,
      driftAmp: 5.5,
      popDelay: 0.48,
      assetPath: RupopiAssets.featNabung,
      isCircular: true,
    ),
    _FloatingStickerSpec(
      id: 'ip_makan',
      fx: 0.97,
      fy: 0.82,
      size: 52,
      baseAngle: -0.10,
      phaseOffset: 2.3,
      driftAmp: 4.0,
      popDelay: 0.58,
      assetPath: RupopiAssets.catMakan,
    ),

    // Top-band floating IP characters & playful vector charms
    _FloatingStickerSpec(
      id: 'charm_flower',
      fx: 0.52,
      fy: 0.09,
      size: 54,
      baseAngle: 0.08,
      phaseOffset: 0.5,
      driftAmp: 5.0,
      popDelay: 0.44,
      charm: _CharmKind.flower,
    ),
    _FloatingStickerSpec(
      id: 'charm_heart',
      fx: 0.23,
      fy: 0.20,
      size: 46,
      baseAngle: -0.10,
      phaseOffset: 1.1,
      driftAmp: 5.0,
      popDelay: 0.45,
      charm: _CharmKind.heart,
    ),
    _FloatingStickerSpec(
      id: 'ip_catat',
      fx: 0.77,
      fy: 0.17,
      size: 48,
      baseAngle: 0.11,
      phaseOffset: 2.1,
      driftAmp: 4.8,
      popDelay: 0.49,
      assetPath: RupopiAssets.featCatat,
    ),
    _FloatingStickerSpec(
      id: 'ip_struk',
      fx: 0.34,
      fy: 0.36,
      size: 44,
      baseAngle: -0.12,
      phaseOffset: 2.9,
      driftAmp: 4.5,
      popDelay: 0.50,
      assetPath: RupopiAssets.featPindaiStruk,
      isCircular: true,
    ),
    _FloatingStickerSpec(
      id: 'charm_coin',
      fx: 0.59,
      fy: 0.32,
      size: 44,
      baseAngle: 0.20,
      phaseOffset: 1.8,
      driftAmp: 5.5,
      popDelay: 0.47,
      charm: _CharmKind.coin,
    ),
    _FloatingStickerSpec(
      id: 'charm_rocket',
      fx: 0.37,
      fy: 0.52,
      size: 34,
      baseAngle: 0.05,
      phaseOffset: 3.6,
      driftAmp: 4.5,
      popDelay: 0.53,
      charm: _CharmKind.rocket,
    ),
    _FloatingStickerSpec(
      id: 'ip_susun',
      fx: 0.68,
      fy: 0.49,
      size: 42,
      baseAngle: -0.09,
      phaseOffset: 4.1,
      driftAmp: 4.2,
      popDelay: 0.52,
      assetPath: RupopiAssets.featSusunUlang,
    ),

    // Lower-flank security & trust charms flanking Rupi
    _FloatingStickerSpec(
      id: 'charm_shield',
      fx: 0.18,
      fy: 0.80,
      size: 44,
      baseAngle: -0.12,
      phaseOffset: 2.4,
      driftAmp: 4.0,
      popDelay: 0.55,
      charm: _CharmKind.shield,
    ),
    _FloatingStickerSpec(
      id: 'charm_lock',
      fx: 0.82,
      fy: 0.72,
      size: 46,
      baseAngle: 0.12,
      phaseOffset: 3.1,
      driftAmp: 4.2,
      popDelay: 0.56,
      charm: _CharmKind.lock,
    ),

    // Crisp playful sparkles & pastel floating micro-dots
    _FloatingStickerSpec(
      id: 'sp_1',
      fx: 0.41,
      fy: 0.17,
      size: 20,
      baseAngle: 0.0,
      phaseOffset: 0.4,
      driftAmp: 3.2,
      popDelay: 0.58,
      charm: _CharmKind.sparkleGold,
    ),
    _FloatingStickerSpec(
      id: 'sp_2',
      fx: 0.56,
      fy: 0.46,
      size: 22,
      baseAngle: 0.0,
      phaseOffset: 2.0,
      driftAmp: 3.0,
      popDelay: 0.59,
      charm: _CharmKind.sparkleGold,
    ),
    _FloatingStickerSpec(
      id: 'sp_3',
      fx: 0.22,
      fy: 0.61,
      size: 26,
      baseAngle: 0.15,
      phaseOffset: 3.3,
      driftAmp: 3.5,
      popDelay: 0.60,
      charm: _CharmKind.sparkleGold,
    ),
    _FloatingStickerSpec(
      id: 'sp_4',
      fx: 0.60,
      fy: 0.22,
      size: 24,
      baseAngle: 0.0,
      phaseOffset: 1.5,
      driftAmp: 3.0,
      popDelay: 0.57,
      charm: _CharmKind.sparkleBlue,
    ),
    _FloatingStickerSpec(
      id: 'dot_1',
      fx: 0.17,
      fy: 0.32,
      size: 14,
      baseAngle: 0.0,
      phaseOffset: 0.9,
      driftAmp: 2.5,
      popDelay: 0.61,
      charm: _CharmKind.dotBlue,
    ),
    _FloatingStickerSpec(
      id: 'dot_2',
      fx: 0.76,
      fy: 0.84,
      size: 13,
      baseAngle: 0.0,
      phaseOffset: 2.7,
      driftAmp: 2.5,
      popDelay: 0.62,
      charm: _CharmKind.dotBlue,
    ),
    _FloatingStickerSpec(
      id: 'dot_3',
      fx: 0.89,
      fy: 0.30,
      size: 11,
      baseAngle: 0.0,
      phaseOffset: 4.2,
      driftAmp: 2.5,
      popDelay: 0.63,
      charm: _CharmKind.dotGreen,
    ),
    _FloatingStickerSpec(
      id: 'dot_4',
      fx: 0.89,
      fy: 0.62,
      size: 22,
      baseAngle: 0.0,
      phaseOffset: 1.7,
      driftAmp: 3.0,
      popDelay: 0.60,
      charm: _CharmKind.dotCoral,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _floatCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5200),
    )..repeat();
  }

  @override
  void dispose() {
    _floatCtrl.dispose();
    super.dispose();
  }

  void _pokeSticker(_FloatingStickerSpec spec) {
    HapticFeedback.lightImpact();
    setState(() {
      _bouncedStickerId = spec.id;
      _bounceEpoch++;
    });
    // Make Rupi glance playfully toward the sticker the user just poked!
    final lookX = ((spec.fx - 0.5) * 2.0).clamp(-1.0, 1.0);
    final lookY = ((spec.fy - 0.70) * 2.0).clamp(-1.0, 1.0);
    widget.mascotController?.setLook(Offset(lookX, lookY));
    widget.onStickerPoke?.call();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final t = widget.entranceProgress.clamp(0.0, 1.0);

        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onPanStart: (d) => _updateDrag(d.localPosition, w, h),
          onPanUpdate: (d) => _updateDrag(d.localPosition, w, h),
          onPanEnd: (_) {
            setState(() => _dragPosition = null);
            widget.mascotController?.setLook(Offset.zero);
          },
          onPanCancel: () {
            setState(() => _dragPosition = null);
            widget.mascotController?.setLook(Offset.zero);
          },
          child: AnimatedBuilder(
            animation: _floatCtrl,
            builder: (_, _) {
              final phase = _floatCtrl.value * math.pi * 2.0;

              // Center hero Rupi radial pop (starts at t=0.40, settles at t=0.78)
              final heroRaw = ((t - 0.40) / 0.38).clamp(0.0, 1.0);
              final heroScale = Curves.easeOutBack.transform(heroRaw);
              final heroBob = math.sin(phase) * 4.5;

              return ClipRect(
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // 1. Opening Beat (t = 0.0 .. 0.58): 3 spinning golden coins tumbling cleanly across pure white
                    if (t < 0.60)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: _OpeningCoinsPainter(progress: t / 0.60),
                          ),
                        ),
                      ),

                    // 2. Living Floating Cloud of Real Rupopi IP Characters & Playful Flat Charms
                    for (final spec in _specs)
                      _buildFloatingSticker(
                        spec: spec,
                        width: w,
                        height: h,
                        entrance: t,
                        phase: phase,
                      ),

                    // 3. Centerpiece Hero Rupi (springs up in middle of the pure-white cloud!)
                    if (heroRaw > 0.01)
                      Positioned(
                        left: w * 0.5 - 64,
                        top: h * 0.72 - 58 + heroBob,
                        child: Opacity(
                          opacity: heroRaw.clamp(0.0, 1.0),
                          child: Transform.scale(
                            scale: heroScale.clamp(0.0, 1.25),
                            child: RupiInteractiveMascot(
                              width: 128,
                              height: 112,
                              mood: RupiMood.celebrating,
                              isStarry: true,
                              externalPhase: _floatCtrl.value,
                              controller: widget.mascotController,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  void _updateDrag(Offset pos, double w, double h) {
    setState(() => _dragPosition = pos);
    final normX = ((pos.dx - w * 0.5) / (w * 0.5)).clamp(-1.0, 1.0);
    final normY = ((pos.dy - h * 0.72) / (h * 0.5)).clamp(-1.0, 1.0);
    widget.mascotController?.setLook(Offset(normX, normY));
  }

  Widget _buildFloatingSticker({
    required _FloatingStickerSpec spec,
    required double width,
    required double height,
    required double entrance,
    required double phase,
  }) {
    final popRaw = ((entrance - spec.popDelay) / 0.34).clamp(0.0, 1.0);
    if (popRaw <= 0.005) return const SizedBox.shrink();

    final popSpring = Curves.easeOutBack.transform(popRaw);
    final opacity = (popRaw * 2.2).clamp(0.0, 1.0);

    // Radial burst from center of cloud (w*0.5, h*0.55) outward to target anchor
    final startX = width * 0.5;
    final startY = height * 0.58;
    final targetX = width * spec.fx;
    final targetY = height * spec.fy;

    final burstT = Curves.easeOutCubic.transform(popRaw);
    var cx = startX + (targetX - startX) * burstT;
    var cy = startY + (targetY - startY) * burstT;

    // Smooth continuous weightless drift
    cx += math.cos(phase + spec.phaseOffset) * (spec.driftAmp * 0.55);
    cy += math.sin(phase + spec.phaseOffset) * spec.driftAmp;

    // Gentle tactile magnetic push when dragging finger nearby
    if (_dragPosition != null) {
      final delta = Offset(cx, cy) - _dragPosition!;
      final dist = delta.distance;
      if (dist > 1 && dist < 110) {
        final push = (1.0 - dist / 110.0) * 16.0;
        cx += (delta.dx / dist) * push;
        cy += (delta.dy / dist) * push;
      }
    }

    final sway =
        spec.baseAngle + math.sin(phase * 0.8 + spec.phaseOffset) * 0.06;

    final childVisual = spec.assetPath != null
        ? _IpStickerChip(
            assetPath: spec.assetPath!,
            size: spec.size,
            isCircular: spec.isCircular,
          )
        : CustomPaint(
            size: Size.square(spec.size),
            painter: _PlayfulCharmPainter(kind: spec.charm!),
          );

    final isBounced = _bouncedStickerId == spec.id;

    return Positioned(
      left: cx - spec.size * 0.5,
      top: cy - spec.size * 0.5,
      child: Opacity(
        opacity: opacity,
        child: Transform.rotate(
          angle: sway,
          child: Transform.scale(
            scale: popSpring.clamp(0.0, 1.28),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _pokeSticker(spec),
              child: TweenAnimationBuilder<double>(
                key: ValueKey<String>(
                  isBounced ? '${spec.id}-$_bounceEpoch' : spec.id,
                ),
                tween: Tween<double>(
                  begin: isBounced ? 1.26 : 1.0,
                  end: 1.0,
                ),
                duration: const Duration(milliseconds: 360),
                curve: Curves.elasticOut,
                builder: (_, bounceScale, child) => Transform.scale(
                  scale: bounceScale,
                  child: child,
                ),
                child: childVisual,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Renders one of Rupopi's real Figma IP PNG characters as a tactile floating
/// die-cut sticker (crisp white rim + soft ambient elevation).
class _IpStickerChip extends StatelessWidget {
  const _IpStickerChip({
    required this.assetPath,
    required this.size,
    required this.isCircular,
  });

  final String assetPath;
  final double size;
  final bool isCircular;

  @override
  Widget build(BuildContext context) {
    final radius = isCircular ? size * 0.5 : size * 0.30;
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: SakuColors.shadow.withValues(alpha: 0.08),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius - 2),
        child: Image.asset(
          assetPath,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.medium,
        ),
      ),
    );
  }
}

/// Opening 0.0s..0.58s tumbling golden coins across pure white (matching frame_01 / frame_06).
class _OpeningCoinsPainter extends CustomPainter {
  const _OpeningCoinsPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.clamp(0.0, 1.0);
    final fadeOut = t > 0.78 ? (1.0 - (t - 0.78) / 0.22).clamp(0.0, 1.0) : 1.0;
    if (fadeOut <= 0.01) return;

    final coins = [
      (x: 0.56, startY: -0.10, endY: 0.58, r: 28.0, spin: 1.6),
      (x: 0.78, startY: 0.14, endY: 0.92, r: 24.0, spin: 2.3),
      (x: 0.30, startY: 0.28, endY: 1.10, r: 22.0, spin: 2.8),
    ];

    for (final c in coins) {
      final eased = Curves.easeInOutCubic.transform(t);
      final cx = size.width * c.x;
      final cy = size.height * (c.startY + (c.endY - c.startY) * eased);
      final squashX = (0.35 + 0.65 * math.cos(t * math.pi * c.spin).abs());

      canvas.save();
      canvas.translate(cx, cy);
      canvas.rotate(t * 0.9);
      canvas.scale(squashX, 1.0);

      // Warm golden coin edge + face
      canvas.drawCircle(
        const Offset(3, 2),
        c.r,
        Paint()..color = const Color(0xFFE59A1A).withValues(alpha: fadeOut),
      );
      canvas.drawCircle(
        Offset.zero,
        c.r,
        Paint()..color = const Color(0xFFFFCA4B).withValues(alpha: fadeOut),
      );
      canvas.drawCircle(
        Offset.zero,
        c.r * 0.68,
        Paint()
          ..color = const Color(0xFFFFDF85).withValues(alpha: fadeOut * 0.85),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _OpeningCoinsPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// Crisp, soft flat-vector charms (no harsh black outlines!) matching the
/// cheerful tactile aesthetic of Family Wallet's welcome illustration.
class _PlayfulCharmPainter extends CustomPainter {
  const _PlayfulCharmPainter({required this.kind});

  final _CharmKind kind;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final c = Offset(w * 0.5, h * 0.5);

    switch (kind) {
      case _CharmKind.heart:
        final p = Path()
          ..moveTo(w * 0.50, h * 0.84)
          ..cubicTo(w * 0.14, h * 0.60, w * 0.06, h * 0.32, w * 0.26, h * 0.18)
          ..cubicTo(w * 0.38, h * 0.10, w * 0.48, h * 0.20, w * 0.50, h * 0.30)
          ..cubicTo(w * 0.52, h * 0.20, w * 0.62, h * 0.10, w * 0.74, h * 0.18)
          ..cubicTo(w * 0.94, h * 0.32, w * 0.86, h * 0.60, w * 0.50, h * 0.84)
          ..close();
        canvas.drawPath(p, Paint()..color = const Color(0xFFF93A22));
        break;

      case _CharmKind.coin:
        canvas.drawOval(
          Rect.fromCenter(center: c + const Offset(2, 2), width: w * 0.78, height: h * 0.92),
          Paint()..color = const Color(0xFFE59A1A),
        );
        canvas.drawOval(
          Rect.fromCenter(center: c, width: w * 0.78, height: h * 0.92),
          Paint()..color = const Color(0xFFFFC94D),
        );
        canvas.drawOval(
          Rect.fromCenter(center: c, width: w * 0.52, height: h * 0.64),
          Paint()..color = const Color(0xFFFFDF8A),
        );
        break;

      case _CharmKind.shield:
        final s = Path()
          ..moveTo(w * 0.50, h * 0.10)
          ..lineTo(w * 0.86, h * 0.24)
          ..quadraticBezierTo(w * 0.86, h * 0.68, w * 0.50, h * 0.90)
          ..quadraticBezierTo(w * 0.14, h * 0.68, w * 0.14, h * 0.24)
          ..close();
        canvas.drawPath(s, Paint()..color = const Color(0xFF28C76F));
        final highlight = Path()
          ..moveTo(w * 0.50, h * 0.16)
          ..lineTo(w * 0.78, h * 0.27)
          ..quadraticBezierTo(w * 0.78, h * 0.62, w * 0.50, h * 0.82)
          ..close();
        canvas.drawPath(
          highlight,
          Paint()..color = const Color(0xFF52DE91).withValues(alpha: 0.45),
        );
        break;

      case _CharmKind.lock:
        // Soft gold shackle
        canvas.drawArc(
          Rect.fromCenter(center: Offset(w * 0.5, h * 0.36), width: w * 0.42, height: h * 0.42),
          math.pi,
          math.pi,
          false,
          Paint()
            ..color = const Color(0xFFF6B73C)
            ..style = PaintingStyle.stroke
            ..strokeWidth = w * 0.12
            ..strokeCap = StrokeCap.round,
        );
        // Plump golden padlock body
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(w * 0.5, h * 0.64), width: w * 0.72, height: h * 0.54),
            Radius.circular(w * 0.18),
          ),
          Paint()..color = const Color(0xFFFFCE5C),
        );
        canvas.drawCircle(
          Offset(w * 0.5, h * 0.63),
          w * 0.075,
          Paint()..color = const Color(0xFFD98B14),
        );
        break;

      case _CharmKind.flower:
        final petalPaint = Paint()..color = const Color(0xFF62B6FF);
        for (var i = 0; i < 6; i++) {
          final a = (i / 6.0) * math.pi * 2.0;
          canvas.drawCircle(
            Offset(c.dx + math.cos(a) * w * 0.24, c.dy + math.sin(a) * h * 0.24),
            w * 0.22,
            petalPaint,
          );
        }
        canvas.drawCircle(c, w * 0.18, Paint()..color = const Color(0xFFFFCE45));
        break;

      case _CharmKind.rocket:
        final body = Path()
          ..moveTo(w * 0.84, h * 0.16)
          ..quadraticBezierTo(w * 0.72, h * 0.62, w * 0.40, h * 0.74)
          ..lineTo(w * 0.26, h * 0.60)
          ..quadraticBezierTo(w * 0.38, h * 0.28, w * 0.84, h * 0.16)
          ..close();
        canvas.drawPath(body, Paint()..color = const Color(0xFFFF4D2E));
        canvas.drawCircle(
          Offset(w * 0.58, h * 0.42),
          w * 0.10,
          Paint()..color = Colors.white,
        );
        // Little flame tail
        canvas.drawCircle(
          Offset(w * 0.22, h * 0.78),
          w * 0.10,
          Paint()..color = const Color(0xFFFFB703),
        );
        break;

      case _CharmKind.sparkleGold:
        _drawFourPointStar(canvas, c, w * 0.46, const Color(0xFFFFCA4B));
        break;

      case _CharmKind.sparkleBlue:
        // Cluster of 3 mini sky-blue stars (like above the coin in reference!)
        _drawFourPointStar(
          canvas,
          Offset(w * 0.22, h * 0.62),
          w * 0.22,
          const Color(0xFF60B5FF),
        );
        _drawFourPointStar(
          canvas,
          Offset(w * 0.52, h * 0.32),
          w * 0.24,
          const Color(0xFF60B5FF),
        );
        _drawFourPointStar(
          canvas,
          Offset(w * 0.82, h * 0.58),
          w * 0.22,
          const Color(0xFF60B5FF),
        );
        break;

      case _CharmKind.dotBlue:
        canvas.drawCircle(c, w * 0.44, Paint()..color = const Color(0xFF62B6FF));
        break;

      case _CharmKind.dotGreen:
        canvas.drawCircle(c, w * 0.44, Paint()..color = const Color(0xFF34D399));
        break;

      case _CharmKind.dotCoral:
        // Sunburst scallop badge (like the coral starburst on the right in reference!)
        final burst = Path();
        const points = 12;
        for (var i = 0; i < points * 2; i++) {
          final a = (i / (points * 2)) * math.pi * 2;
          final r = i.isEven ? w * 0.48 : w * 0.37;
          final pt = Offset(c.dx + math.cos(a) * r, c.dy + math.sin(a) * r);
          if (i == 0) {
            burst.moveTo(pt.dx, pt.dy);
          } else {
            burst.lineTo(pt.dx, pt.dy);
          }
        }
        burst.close();
        canvas.drawPath(burst, Paint()..color = const Color(0xFFFF4D2E));
        break;
    }
  }

  void _drawFourPointStar(Canvas canvas, Offset center, double r, Color color) {
    final p = Path()
      ..moveTo(center.dx, center.dy - r)
      ..quadraticBezierTo(center.dx, center.dy, center.dx + r, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy + r)
      ..quadraticBezierTo(center.dx, center.dy, center.dx - r, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy - r)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _PlayfulCharmPainter oldDelegate) =>
      oldDelegate.kind != kind;
}
