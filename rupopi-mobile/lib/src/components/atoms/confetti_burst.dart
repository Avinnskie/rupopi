import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';

/// Vibrant physics-driven celebration confetti burst combining an initial
/// radial burst from the checkmark + festive falling ribbons across the screen.
class ConfettiBurst extends StatefulWidget {
  const ConfettiBurst({
    super.key,
    this.particleCount = 110,
    this.duration = const Duration(milliseconds: 4600),
    this.originFraction = const Offset(0.5, 0.36),
  });

  final int particleCount;
  final Duration duration;
  final Offset originFraction;

  @override
  State<ConfettiBurst> createState() => _ConfettiBurstState();
}

class _ConfettiBurstState extends State<ConfettiBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final List<_ConfettiParticle> _particles;

  static const _palette = [
    SakuColors.lime,
    Colors.white,
    Color(0xFFFFC546), // Rupi yellow
    Color(0xFFDC5E48), // coral
    Color(0xFF41CAFA), // banknote blue
    Color(0xFFE07843), // warm orange
    Color(0xFF6B4CC4), // violet
  ];

  @override
  void initState() {
    super.initState();
    final rng = math.Random(42);
    _particles = List.generate(widget.particleCount, (index) {
      final isTopShower = index >= (widget.particleCount * 0.62);
      if (isTopShower) {
        // Second festive shower cascading from the top edge
        return _ConfettiParticle(
          isTopShower: true,
          startXFrac: rng.nextDouble(),
          delaySec: 0.15 + rng.nextDouble() * 0.9,
          vx: (rng.nextDouble() - 0.5) * 95,
          vy: 70 + rng.nextDouble() * 140,
          gravity: 165 + rng.nextDouble() * 110,
          drag: 0.35 + rng.nextDouble() * 0.25,
          size: 9 + rng.nextDouble() * 8,
          aspect: 0.42 + rng.nextDouble() * 0.45,
          rotation: rng.nextDouble() * math.pi * 2,
          spinSpeed: (rng.nextDouble() - 0.5) * 10,
          flutterPhase: rng.nextDouble() * math.pi * 2,
          flutterSpeed: 4 + rng.nextDouble() * 5,
          color: _palette[index % _palette.length],
          shape: index % 3,
        );
      }

      // Primary radial burst exploding outward from the checkmark
      final angle = -math.pi / 2 + (rng.nextDouble() - 0.5) * math.pi * 1.75;
      final speed = 200 + rng.nextDouble() * 420;
      return _ConfettiParticle(
        isTopShower: false,
        startXFrac: widget.originFraction.dx,
        delaySec: 0.06 + rng.nextDouble() * 0.16,
        vx: math.cos(angle) * speed,
        vy: math.sin(angle) * speed - 85,
        gravity: 290 + rng.nextDouble() * 175,
        drag: 0.62 + rng.nextDouble() * 0.35,
        size: 10 + rng.nextDouble() * 8,
        aspect: 0.45 + rng.nextDouble() * 0.45,
        rotation: rng.nextDouble() * math.pi * 2,
        spinSpeed: (rng.nextDouble() - 0.5) * 12,
        flutterPhase: rng.nextDouble() * math.pi * 2,
        flutterSpeed: 5 + rng.nextDouble() * 6,
        color: _palette[index % _palette.length],
        shape: index % 3,
      );
    });

    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (_, _) => CustomPaint(
          size: Size.infinite,
          painter: _ConfettiPainter(
            particles: _particles,
            progress: _controller.value,
            durationSec: widget.duration.inMilliseconds / 1000.0,
            originFraction: widget.originFraction,
          ),
        ),
      ),
    );
  }
}

class _ConfettiParticle {
  const _ConfettiParticle({
    required this.isTopShower,
    required this.startXFrac,
    required this.delaySec,
    required this.vx,
    required this.vy,
    required this.gravity,
    required this.drag,
    required this.size,
    required this.aspect,
    required this.rotation,
    required this.spinSpeed,
    required this.flutterPhase,
    required this.flutterSpeed,
    required this.color,
    required this.shape,
  });

  final bool isTopShower;
  final double startXFrac;
  final double delaySec;
  final double vx;
  final double vy;
  final double gravity;
  final double drag;
  final double size;
  final double aspect;
  final double rotation;
  final double spinSpeed;
  final double flutterPhase;
  final double flutterSpeed;
  final Color color;
  final int shape;
}

class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter({
    required this.particles,
    required this.progress,
    required this.durationSec,
    required this.originFraction,
  });

  final List<_ConfettiParticle> particles;
  final double progress;
  final double durationSec;
  final Offset originFraction;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || progress >= 1) return;

    final elapsed = progress * durationSec;
    final globalAlpha = progress < 0.78
        ? 1.0
        : (1.0 - ((progress - 0.78) / 0.22)).clamp(0.0, 1.0);

    for (final p in particles) {
      final t = elapsed - p.delaySec;
      if (t <= 0) continue;

      final originX = p.isTopShower
          ? size.width * p.startXFrac
          : size.width * originFraction.dx;
      final originY =
          p.isTopShower ? -16.0 : size.height * originFraction.dy;

      final damping = (1 - math.exp(-p.drag * t)) / p.drag;
      final flutter =
          math.sin(t * p.flutterSpeed + p.flutterPhase) * 18 * math.min(t, 1.5);
      final x = originX + p.vx * damping + flutter;
      final y = originY + p.vy * damping + 0.5 * p.gravity * t * t;

      if (y > size.height + 30 || x < -30 || x > size.width + 30) continue;

      final paint = Paint()
        ..color = p.color.withValues(alpha: globalAlpha)
        ..style = PaintingStyle.fill;

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.rotation + p.spinSpeed * t);
      final flipY = math.cos(t * p.flutterSpeed + p.flutterPhase).abs().clamp(0.28, 1.0);
      canvas.scale(1.0, flipY);

      if (p.shape == 0) {
        final rect = Rect.fromCenter(
          center: Offset.zero,
          width: p.size * 1.25,
          height: p.size * p.aspect,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(2.5)),
          paint,
        );
      } else if (p.shape == 1) {
        canvas.drawCircle(Offset.zero, p.size * 0.42, paint);
      } else {
        final r = p.size * 0.55;
        final path = Path()
          ..moveTo(0, -r)
          ..lineTo(r * 0.72, 0)
          ..lineTo(0, r)
          ..lineTo(-r * 0.72, 0)
          ..close();
        canvas.drawPath(path, paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
