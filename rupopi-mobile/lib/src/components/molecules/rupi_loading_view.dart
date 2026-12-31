import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/sound_feedback_service.dart';

import '../atoms/index.dart';

/// Minimalist pure-white loading state starring a calm, gently floating Rupi.
/// Keeps subtle interactive delight (gaze tracking + quiet tap hop) without
/// visual clutter, orbiting shapes, or extra instruction badges.
class RupiLoadingView extends StatefulWidget {
  const RupiLoadingView({
    super.key,
    this.message = 'Sebentar ya...',
    this.showBrandTitle = true,
    this.onRetry,
  });

  final String message;
  final bool showBrandTitle;

  /// Kalau diisi, [message] dianggap kabar gagal dan ada tombol untuk mencoba
  /// lagi sebagai ganti garis yang bergerak.
  final VoidCallback? onRetry;

  @override
  State<RupiLoadingView> createState() => _RupiLoadingViewState();
}

class _RupiLoadingViewState extends State<RupiLoadingView>
    with TickerProviderStateMixin {
  late final AnimationController _loopCtrl;
  late final AnimationController _pokeCtrl;
  final RupiMascotController _mascotCtrl = RupiMascotController();

  int _pokeCount = 0;
  RupiMood _mood = RupiMood.happy;

  @override
  void initState() {
    super.initState();
    _loopCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat();
    _pokeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
    );
  }

  @override
  void dispose() {
    _loopCtrl.dispose();
    _pokeCtrl.dispose();
    _mascotCtrl.dispose();
    super.dispose();
  }

  void _handlePoke() {
    SoundFeedbackService.playRupi();
    SoundFeedbackService.hapticTick();
    _mascotCtrl.jump();
    _pokeCtrl.forward(from: 0);

    setState(() {
      _pokeCount++;
      _mood = _pokeCount.isOdd ? RupiMood.wink : RupiMood.proud;
    });
  }

  void _updateGaze(Offset localPosition, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final dx = ((localPosition.dx / size.width) * 2 - 1).clamp(-1.0, 1.0);
    final dy = ((localPosition.dy / size.height) * 2 - 1).clamp(-1.0, 1.0);
    _mascotCtrl.setLook(Offset(dx, dy));
  }

  void _resetGaze() {
    _mascotCtrl.setLook(null);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewportSize = Size(
          constraints.maxWidth.isFinite ? constraints.maxWidth : 360,
          constraints.maxHeight.isFinite ? constraints.maxHeight : 780,
        );

        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onPanDown: (d) => _updateGaze(d.localPosition, viewportSize),
          onPanUpdate: (d) => _updateGaze(d.localPosition, viewportSize),
          onPanEnd: (_) => _resetGaze(),
          onPanCancel: _resetGaze,
          child: ColoredBox(
            color: SakuColors.canvas,
            child: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Calm floating Rupi with soft aura & quiet tap hop
                      GestureDetector(
                        onTap: _handlePoke,
                        behavior: HitTestBehavior.opaque,
                        child: Semantics(
                          container: true,
                          button: true,
                          label: 'Maskot Rupi',
                          child: SizedBox(
                            width: 136,
                            height: 120,
                            child: AnimatedBuilder(
                              animation: Listenable.merge([
                                _loopCtrl,
                                _pokeCtrl,
                              ]),
                              builder: (context, _) {
                                final t = _loopCtrl.value;
                                final tau = math.pi * 2;
                                // Gentle breathing float instead of busy hop
                                final floatWave = 0.5 - 0.5 * math.cos(t * tau);
                                final pokeArc = _pokeCtrl.isAnimating
                                    ? math.sin(_pokeCtrl.value * math.pi)
                                    : 0.0;
                                final liftY =
                                    -(floatWave * 6.0) - (pokeArc * 15.0);
                                final tilt =
                                    math.sin(t * tau) * 0.022 +
                                    (pokeArc *
                                        (_pokeCount.isOdd ? 0.055 : -0.055));
                                final shadowScale = (1.0 -
                                        (floatWave * 0.12) -
                                        (pokeArc * 0.22))
                                    .clamp(0.62, 1.0);
                                final earLift =
                                    (floatWave * 0.22 + pokeArc * 0.55)
                                        .clamp(-1.0, 1.0);

                                return Stack(
                                  alignment: Alignment.center,
                                  clipBehavior: Clip.none,
                                  children: [
                                    // Whisper-soft radial tint + subtle tap ripple
                                    Positioned.fill(
                                      child: IgnorePointer(
                                        child: CustomPaint(
                                          painter: _MinimalRupiHaloPainter(
                                            phase: t,
                                            pokeProgress: _pokeCtrl.value,
                                            isPokeAnimating:
                                                _pokeCtrl.isAnimating,
                                          ),
                                        ),
                                      ),
                                    ),

                                    // Ultra-subtle ground shadow
                                    Positioned(
                                      bottom: 12,
                                      child: Transform.scale(
                                        scaleX: shadowScale,
                                        scaleY: 0.85,
                                        child: Container(
                                          width: 52,
                                          height: 8,
                                          decoration: BoxDecoration(
                                            color: SakuColors.ink.withValues(
                                              alpha: 0.07 * shadowScale,
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                        ),
                                      ),
                                    ),

                                    // Floating Rupi mascot
                                    Transform.translate(
                                      offset: Offset(0, liftY - 2),
                                      child: Transform.rotate(
                                        angle: tilt,
                                        child: RupiInteractiveMascot(
                                          width: 86,
                                          height: 76,
                                          mood: _mood,
                                          isStarry: _pokeCtrl.isAnimating,
                                          interactive: false,
                                          enableSound: false,
                                          externalPhase: t,
                                          externalEarLift: earLift,
                                          controller: _mascotCtrl,
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      if (widget.showBrandTitle) ...[
                        const Text(
                          'Rupopi',
                          style: TextStyle(
                            color: SakuColors.ink,
                            fontSize: 18.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                      ],

                      Text(
                        widget.message,
                        textAlign: TextAlign.center,
                        maxLines: widget.onRetry == null ? 1 : 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: SakuColors.inkMuted,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Razor-thin minimalist dark-ink gliding indicator
                      if (widget.onRetry != null)
                        PillButton(
                          label: 'Coba Lagi',
                          onPressed: widget.onRetry,
                        )
                      else
                        AnimatedBuilder(
                          animation: _loopCtrl,
                          builder: (context, _) {
                            final slide =
                                0.5 - 0.5 * math.cos(_loopCtrl.value * math.pi * 2);
                            return Container(
                              width: 68,
                              height: 3,
                              decoration: BoxDecoration(
                                color: SakuColors.softSurface,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Align(
                                alignment: Alignment(-1.0 + (slide * 2.0), 0),
                                child: Container(
                                  width: 24,
                                  height: 3,
                                  decoration: BoxDecoration(
                                    color: SakuColors.ink,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _MinimalRupiHaloPainter extends CustomPainter {
  const _MinimalRupiHaloPainter({
    required this.phase,
    required this.pokeProgress,
    required this.isPokeAnimating,
  });

  final double phase;
  final double pokeProgress;
  final bool isPokeAnimating;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2 - 2);
    final breathe = 0.5 + 0.5 * math.sin(phase * math.pi * 2);
    final radius = 50.0 + breathe * 4.0;

    // Single whisper-soft diffused glow with zero hard edges
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          SakuColors.limeSoft.withValues(alpha: 0.42),
          SakuColors.limeSoft.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, glowPaint);

    // Subtle single hairline ripple only when user gently taps Rupi
    if (isPokeAnimating && pokeProgress > 0 && pokeProgress < 1) {
      final eased = Curves.easeOutCubic.transform(pokeProgress);
      final alpha = (1.0 - eased).clamp(0.0, 1.0);
      canvas.drawCircle(
        center,
        36.0 + eased * 26.0,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4 * alpha
          ..color = SakuColors.ink.withValues(alpha: 0.16 * alpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MinimalRupiHaloPainter oldDelegate) {
    return oldDelegate.phase != phase ||
        oldDelegate.pokeProgress != pokeProgress ||
        oldDelegate.isPokeAnimating != isPokeAnimating;
  }
}
