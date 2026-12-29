import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';

/// Expressive acoustic voice visualizer wrapping a focal character (Rupi) with:
/// - Smoothly morphing Electric Lime & Mint organic soundwave blobs
/// - 3 staggered expanding sonar ripple rings driven by live mic volume
/// - Orbiting acoustic micro-sparks while capturing voice
/// - A symmetric 13-bar live soundwave equalizer strip beneath the mascot
class VoiceWaveHalo extends StatefulWidget {
  const VoiceWaveHalo({
    super.key,
    required this.isListening,
    required this.soundLevel,
    required this.child,
    this.size = 132,
  });

  final bool isListening;
  final double soundLevel;
  final Widget child;
  final double size;

  @override
  State<VoiceWaveHalo> createState() => _VoiceWaveHaloState();
}

class _VoiceWaveHaloState extends State<VoiceWaveHalo>
    with TickerProviderStateMixin {
  late final AnimationController _waveCtrl;
  late final AnimationController _activeCtrl;
  double _smoothedLevel = 0.0;

  @override
  void initState() {
    super.initState();
    _waveCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    _activeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
      value: widget.isListening ? 1.0 : 0.0,
    );
    if (widget.isListening) {
      _waveCtrl.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant VoiceWaveHalo oldWidget) {
    super.didUpdateWidget(oldWidget);
    final target = widget.isListening ? widget.soundLevel.clamp(0.0, 1.0) : 0.0;
    _smoothedLevel = _smoothedLevel + (target - _smoothedLevel) * 0.45;

    if (widget.isListening && !oldWidget.isListening) {
      _waveCtrl.repeat();
      _activeCtrl.forward();
    } else if (!widget.isListening && oldWidget.isListening) {
      _activeCtrl.reverse().then((_) {
        if (mounted && !widget.isListening) {
          _waveCtrl.stop();
        }
      });
    }
  }

  @override
  void dispose() {
    _waveCtrl.dispose();
    _activeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeLevel = math.max(_smoothedLevel, widget.soundLevel.clamp(0.0, 1.0));

    return AnimatedBuilder(
      animation: Listenable.merge([_waveCtrl, _activeCtrl]),
      builder: (context, child) {
        final phase = _waveCtrl.value;
        final activeT = Curves.easeOutCubic.transform(_activeCtrl.value);
        final breatheScale = widget.isListening
            ? 1.0 + (0.045 * math.sin(phase * math.pi * 2)) + (activeLevel * 0.06)
            : 1.0;

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: widget.size,
              height: widget.size,
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  if (activeT > 0.01)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: _OrganicVoiceAuraPainter(
                            phase: phase,
                            active: activeT,
                            level: activeLevel,
                          ),
                        ),
                      ),
                    ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    width: widget.size * (0.64 + activeT * 0.05 + activeLevel * 0.04),
                    height: widget.size * (0.64 + activeT * 0.05 + activeLevel * 0.04),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color.lerp(
                        SakuColors.softSurface,
                        SakuColors.limeSoft,
                        activeT,
                      ),
                      border: Border.all(
                        color: Color.lerp(
                          SakuColors.border,
                          SakuColors.limeDeep.withValues(alpha: 0.65),
                          activeT,
                        )!,
                        width: 1.0 + activeT * 0.8,
                      ),
                    ),
                  ),
                  Transform.scale(
                    scale: breatheScale,
                    child: child,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            _VoiceEqualizerStrip(
              phase: phase,
              active: activeT,
              level: activeLevel,
            ),
          ],
        );
      },
      child: widget.child,
    );
  }
}

class _OrganicVoiceAuraPainter extends CustomPainter {
  const _OrganicVoiceAuraPainter({
    required this.phase,
    required this.active,
    required this.level,
  });

  final double phase;
  final double active;
  final double level;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseRadius = size.shortestSide * 0.36;
    final tau = math.pi * 2;
    final angleShift = phase * tau;

    // 1. Three staggered expanding sonar rings
    for (var i = 0; i < 3; i++) {
      final p = (phase + i / 3.0) % 1.0;
      final eased = Curves.easeOutCubic.transform(p);
      final ringRadius =
          baseRadius * (0.95 + eased * (0.62 + level * 0.22)) * active;
      final alpha = (1.0 - eased) * 0.42 * active;
      if (alpha <= 0.01) continue;

      final ringPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6 + (1.0 - eased) * 1.2
        ..color = (i.isEven ? SakuColors.limeDeep : SakuColors.lime)
            .withValues(alpha: alpha);
      canvas.drawCircle(center, ringRadius, ringPaint);
    }

    // 2. Outer fluid morphing Electric Lime sound blob
    _drawMorphingBlob(
      canvas: canvas,
      center: center,
      radius: baseRadius * (1.08 + level * 0.16) * (0.85 + 0.15 * active),
      wobble: (3.8 + level * 6.5) * active,
      freqA: 3,
      freqB: 5,
      shiftA: angleShift,
      shiftB: -angleShift * 1.4,
      color: SakuColors.lime.withValues(alpha: 0.42 * active),
    );

    // 3. Inner counter-rotating Mint acoustic blob
    _drawMorphingBlob(
      canvas: canvas,
      center: center,
      radius: baseRadius * (1.01 + level * 0.12) * (0.85 + 0.15 * active),
      wobble: (3.0 + level * 5.0) * active,
      freqA: 4,
      freqB: 2,
      shiftA: -angleShift * 1.2,
      shiftB: angleShift * 0.8,
      color: SakuColors.cardBlue.withValues(alpha: 0.24 * active),
    );

    // 4. Orbiting micro acoustic sparks around the field
    const sparkCount = 6;
    for (var i = 0; i < sparkCount; i++) {
      final theta = angleShift * 0.5 + (i * tau / sparkCount);
      final pulse = 0.5 + 0.5 * math.sin(angleShift * 2 + i * 1.3);
      final orbitR = baseRadius * (1.28 + pulse * 0.14 + level * 0.12);
      final pos = Offset(
        center.dx + math.cos(theta) * orbitR,
        center.dy + math.sin(theta) * orbitR,
      );
      final dotR = (1.6 + pulse * 1.4) * active;
      final dotPaint = Paint()
        ..color = (i.isEven ? SakuColors.limeDeep : SakuColors.ink)
            .withValues(alpha: (0.25 + pulse * 0.45) * active);
      canvas.drawCircle(pos, dotR, dotPaint);
    }
  }

  void _drawMorphingBlob({
    required Canvas canvas,
    required Offset center,
    required double radius,
    required double wobble,
    required int freqA,
    required int freqB,
    required double shiftA,
    required double shiftB,
    required Color color,
  }) {
    const segments = 56;
    final path = Path();
    for (var i = 0; i <= segments; i++) {
      final t = (i / segments) * math.pi * 2;
      final delta =
          math.sin(freqA * t + shiftA) * wobble +
          math.cos(freqB * t + shiftB) * (wobble * 0.55);
      final r = radius + delta;
      final x = center.dx + math.cos(t) * r;
      final y = center.dy + math.sin(t) * r;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _OrganicVoiceAuraPainter oldDelegate) {
    return oldDelegate.phase != phase ||
        oldDelegate.active != active ||
        oldDelegate.level != level;
  }
}

class _VoiceEqualizerStrip extends StatelessWidget {
  const _VoiceEqualizerStrip({
    required this.phase,
    required this.active,
    required this.level,
  });

  final double phase;
  final double active;
  final double level;

  @override
  Widget build(BuildContext context) {
    const barCount = 13;
    const maxBarHeight = 26.0;
    const minBarHeight = 4.0;
    final tau = math.pi * 2;

    return SizedBox(
      height: maxBarHeight + 2,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: List.generate(barCount, (i) {
          final mid = (barCount - 1) / 2.0;
          final dist = (i - mid).abs() / mid; // 0 at center .. 1 at edges
          final envelope = math.cos(dist * math.pi * 0.48).clamp(0.18, 1.0);

          final harmonicA =
              0.5 + 0.5 * math.sin(phase * tau * 2.0 + i * 0.72);
          final harmonicB =
              0.5 + 0.5 * math.cos(phase * tau * 3.0 - i * 1.15);
          final combinedWave = (harmonicA * 0.62 + harmonicB * 0.38);
          final energy = (0.34 + 0.66 * math.max(level, combinedWave)) * active;

          final barHeight =
              minBarHeight + (maxBarHeight - minBarHeight) * envelope * energy;

          final barColor = active > 0.05
              ? Color.lerp(
                  SakuColors.ink,
                  SakuColors.limeDeep,
                  (1.0 - dist) * 0.55 * active,
                )!
              : SakuColors.border;

          return Container(
            width: 3.5,
            height: barHeight,
            margin: const EdgeInsets.symmetric(horizontal: 2.2),
            decoration: BoxDecoration(
              color: barColor,
              borderRadius: BorderRadius.circular(999),
            ),
          );
        }),
      ),
    );
  }
}

/// Tactile circular Mic button with expanding Electric Lime sonar rings and a
/// live dancing 3-bar soundwave icon while voice input is active.
class VoiceMicPulseButton extends StatefulWidget {
  const VoiceMicPulseButton({
    super.key,
    required this.isListening,
    required this.hasAmount,
    required this.soundLevel,
    required this.onTap,
  });

  final bool isListening;
  final bool hasAmount;
  final double soundLevel;
  final VoidCallback onTap;

  @override
  State<VoiceMicPulseButton> createState() => _VoiceMicPulseButtonState();
}

class _VoiceMicPulseButtonState extends State<VoiceMicPulseButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseCtrl;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    if (widget.isListening) {
      _pulseCtrl.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant VoiceMicPulseButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isListening && !_pulseCtrl.isAnimating) {
      _pulseCtrl.repeat();
    } else if (!widget.isListening && _pulseCtrl.isAnimating) {
      _pulseCtrl.stop();
      _pulseCtrl.reset();
    }
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final level = widget.soundLevel.clamp(0.0, 1.0);

    return Tooltip(
      message: widget.isListening ? 'Berhenti merekam' : 'Mulai bicara',
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: 56,
          height: 56,
          child: AnimatedBuilder(
            animation: _pulseCtrl,
            builder: (context, _) {
              final t = _pulseCtrl.value;
              final ringA = Curves.easeOutCubic.transform(t);
              final ringB = Curves.easeOutCubic.transform((t + 0.5) % 1.0);

              return Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  if (widget.isListening) ...[
                    _MicSonarRing(
                      progress: ringA,
                      baseSize: 52,
                      boost: level * 12,
                    ),
                    _MicSonarRing(
                      progress: ringB,
                      baseSize: 52,
                      boost: level * 8,
                    ),
                  ],
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: widget.isListening
                          ? SakuColors.lime
                          : (widget.hasAmount
                              ? SakuColors.softSurface
                              : SakuColors.inkFill),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: widget.isListening
                            ? SakuColors.limeDeep
                            : (widget.hasAmount
                                ? SakuColors.border
                                : SakuColors.inkFill),
                        width: widget.isListening ? 1.5 : 1,
                      ),
                    ),
                    child: Center(
                      child: widget.isListening
                          ? _MiniButtonEqualizer(phase: t, level: level)
                          : Icon(
                              Icons.mic_rounded,
                              size: 23,
                              color: widget.hasAmount
                                  ? SakuColors.ink
                                  : SakuColors.lime,
                            ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _MicSonarRing extends StatelessWidget {
  const _MicSonarRing({
    required this.progress,
    required this.baseSize,
    required this.boost,
  });

  final double progress;
  final double baseSize;
  final double boost;

  @override
  Widget build(BuildContext context) {
    final size = baseSize + (progress * (20 + boost));
    final opacity = (1.0 - progress) * 0.55;
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: SakuColors.limeDeep.withValues(alpha: opacity),
            width: 1.8,
          ),
        ),
      ),
    );
  }
}

class _MiniButtonEqualizer extends StatelessWidget {
  const _MiniButtonEqualizer({
    required this.phase,
    required this.level,
  });

  final double phase;
  final double level;

  @override
  Widget build(BuildContext context) {
    const weights = [0.65, 1.0, 0.78, 0.92, 0.6];
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: List.generate(weights.length, (i) {
        final wave =
            0.5 + 0.5 * math.sin(phase * math.pi * 2 * 2 + i * 1.15);
        final h = 6.0 + 13.0 * weights[i] * math.max(level, wave);
        return Container(
          width: 3,
          height: h,
          margin: const EdgeInsets.symmetric(horizontal: 1.4),
          decoration: BoxDecoration(
            color: SakuColors.onRupi,
            borderRadius: BorderRadius.circular(999),
          ),
        );
      }),
    );
  }
}
