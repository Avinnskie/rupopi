import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/sound_feedback_service.dart';

import '../atoms/confetti_burst.dart';
import '../atoms/rupi_rive_mascot.dart';

/// Celebratory full-screen confirmation mirroring our finalized Figma Motion 08E
/// Duolingo-style Rupi reveal, powered by [RupiInteractiveMascot] (Rive 0.14
/// runtime + articulated interactive vector rig):
/// 1. Seamless mint cloud portal + solo rocket contrail & spinning star launch
/// 2. Portal sweep + wide-eyed Rupi rocket ascent + diagonal speed streaks
/// 3. Descending spinning golden star medallion diving into squashed vibrating
///    Rupi + volumetric golden beam & sculpted fluffy cloud-band wipe
/// 4. Explosive climax swap to starry-eyed interactive Rupi with elastic leap,
///    dual shockwaves, golden cape aura, rising gold orbs, confetti, bouncy
///    checkmark, title, rolling Rupiah counter, and chime + heavy haptic
/// 5. Lively cartoon bounce idle + happy Duolingo eye-squeeze blink +
///    interactive poke-to-jump on Rupi + post-animation reveal of
///    "Tekan dimana saja untuk kembali".
class SuccessConfirmationOverlay extends StatefulWidget {
  const SuccessConfirmationOverlay({
    super.key,
    required this.amount,
    required this.title,
    required this.subtitle,
    this.isPositive,
    this.buttonLabel = 'Tekan dimana saja untuk kembali',
  });

  final double amount;
  final String title;
  final String subtitle;

  /// When non-null, formats the amount with a leading `+` (true) or `-` (false).
  final bool? isPositive;
  final String buttonLabel;

  static Future<void> show(
    BuildContext context, {
    required double amount,
    required String title,
    required String subtitle,
    bool? isPositive,
    String buttonLabel = 'Tekan dimana saja untuk kembali',
  }) {
    return Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: true,
        transitionDuration: const Duration(milliseconds: 240),
        reverseTransitionDuration: const Duration(milliseconds: 200),
        pageBuilder: (_, _, _) => SuccessConfirmationOverlay(
          amount: amount,
          title: title,
          subtitle: subtitle,
          isPositive: isPositive,
          buttonLabel: buttonLabel,
        ),
        transitionsBuilder: (_, anim, _, child) => FadeTransition(
          opacity: anim,
          child: child,
        ),
      ),
    );
  }

  @override
  State<SuccessConfirmationOverlay> createState() =>
      _SuccessConfirmationOverlayState();
}

class _SuccessConfirmationOverlayState extends State<SuccessConfirmationOverlay>
    with TickerProviderStateMixin {
  static const double _climaxT = 0.56;

  AnimationController? _revealCtrl;
  AnimationController? _idleCtrl;
  AnimationController? _hintCtrl;
  RupiMascotController? _mascotCtrl;

  Animation<double>? _checkScale;
  Animation<double>? _titleFade;
  Animation<double>? _titleScale;
  Animation<double>? _amountProgress;
  Animation<double>? _amountFade;
  Animation<double>? _amountPop;
  Animation<double>? _subtitleFade;
  Animation<Offset>? _subtitleSlide;
  Animation<double>? _hintFade;
  Animation<Offset>? _hintSlide;

  bool _climaxTriggered = false;

  void _ensureInitialized() {
    if (_revealCtrl != null) return;

    SoundFeedbackService.playPop();

    final revealCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    final idleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat();
    final hintCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );

    _revealCtrl = revealCtrl;
    _idleCtrl = idleCtrl;
    _hintCtrl = hintCtrl;
    _mascotCtrl = RupiMascotController();

    _checkScale = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: revealCtrl,
        curve: const Interval(0.56, 0.78, curve: Curves.elasticOut),
      ),
    );

    _titleFade = CurvedAnimation(
      parent: revealCtrl,
      curve: const Interval(0.58, 0.73, curve: Curves.easeOut),
    );

    _titleScale = Tween<double>(begin: 0.84, end: 1.0).animate(
      CurvedAnimation(
        parent: revealCtrl,
        curve: const Interval(0.58, 0.77, curve: Curves.easeOutBack),
      ),
    );

    _amountProgress = CurvedAnimation(
      parent: revealCtrl,
      curve: const Interval(0.60, 0.94, curve: Curves.easeOutCubic),
    );

    _amountFade = CurvedAnimation(
      parent: revealCtrl,
      curve: const Interval(0.58, 0.70, curve: Curves.easeOut),
    );

    _amountPop = Tween<double>(begin: 0.74, end: 1.0).animate(
      CurvedAnimation(
        parent: revealCtrl,
        curve: const Interval(0.58, 0.79, curve: Curves.easeOutBack),
      ),
    );

    _subtitleFade = CurvedAnimation(
      parent: revealCtrl,
      curve: const Interval(0.73, 0.92, curve: Curves.easeOut),
    );

    _subtitleSlide =
        Tween<Offset>(begin: const Offset(0, 0.28), end: Offset.zero).animate(
          CurvedAnimation(
            parent: revealCtrl,
            curve: const Interval(0.73, 0.94, curve: Curves.easeOutCubic),
          ),
        );

    _hintFade = CurvedAnimation(
      parent: hintCtrl,
      curve: Curves.easeOutCubic,
    );

    _hintSlide =
        Tween<Offset>(begin: const Offset(0, 0.45), end: Offset.zero).animate(
          CurvedAnimation(
            parent: hintCtrl,
            curve: Curves.easeOutCubic,
          ),
        );

    revealCtrl.addListener(_onRevealTick);
    revealCtrl.addStatusListener(_onRevealStatus);
    revealCtrl.forward();
  }

  @override
  void initState() {
    super.initState();
    _ensureInitialized();
  }

  @override
  void reassemble() {
    super.reassemble();
    _ensureInitialized();
  }

  void _onRevealTick() {
    final revealCtrl = _revealCtrl;
    if (revealCtrl == null) return;
    if (!_climaxTriggered && revealCtrl.value >= _climaxT) {
      _climaxTriggered = true;
      _mascotCtrl?.celebrate();
      SoundFeedbackService.playSuccessChime();
      try {
        HapticFeedback.heavyImpact();
      } catch (_) {}
      if (mounted) {
        setState(() {});
      }
    }
  }

  void _onRevealStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && mounted) {
      _hintCtrl?.forward();
    }
  }

  @override
  void dispose() {
    _revealCtrl?.removeListener(_onRevealTick);
    _revealCtrl?.removeStatusListener(_onRevealStatus);
    _revealCtrl?.dispose();
    _idleCtrl?.dispose();
    _hintCtrl?.dispose();
    _mascotCtrl?.dispose();
    super.dispose();
  }

  String _formatAmount(double value) {
    if (widget.isPositive == null) {
      return SakuFormatters.rupiah(value);
    }
    return SakuFormatters.rupiah(
      value,
      withSign: true,
      isPositive: widget.isPositive!,
    );
  }

  _MascotPose _computeMascotPose(double t, double idlePhase) {
    if (t < 0.18) {
      return const _MascotPose(
        opacity: 0.0,
        dx: 0.0,
        dy: 250.0,
        scaleX: 0.68,
        scaleY: 1.38,
        rotation: -0.09,
        earLift: -0.7,
        blink: 0.0,
      );
    }

    if (t < 0.37) {
      // Rocket ascent AFTER solo contrail clears
      final p = ((t - 0.18) / 0.19).clamp(0.0, 1.0);
      final easeBack = Curves.easeOutBack.transform(p);
      final easeCubic = Curves.easeOutCubic.transform(p);
      return _MascotPose(
        opacity: (p * 3.5).clamp(0.0, 1.0),
        dx: 0.0,
        dy: lerpDouble(250.0, -22.0, easeBack)!,
        scaleX: lerpDouble(0.70, 1.02, easeCubic)!,
        scaleY: lerpDouble(1.36, 0.98, easeCubic)!,
        rotation: lerpDouble(-0.12, 0.0, easeCubic)!,
        earLift: lerpDouble(-0.7, 0.4, easeCubic)!,
        blink: 0.0,
      );
    }

    if (t < _climaxT) {
      // Deep Duolingo anticipation squash + charge-up tremor as Medali Bintang dives in
      final p = ((t - 0.37) / (_climaxT - 0.37)).clamp(0.0, 1.0);
      final ease = Curves.easeInOutCubic.transform(p);
      return _MascotPose(
        opacity: 1.0,
        dx: math.sin(p * math.pi * 12.0) * 5.0 * ease,
        dy: lerpDouble(-22.0, 22.0, ease)!,
        scaleX: lerpDouble(1.02, 1.28, ease)!,
        scaleY: lerpDouble(0.98, 0.70, ease)!,
        rotation: math.sin(p * math.pi * 6.0) * 0.05 * ease,
        earLift: lerpDouble(0.4, -0.5, ease)!,
        blink: (p > 0.65 ? ((p - 0.65) / 0.35) * 0.85 : 0.0),
      );
    }

    if (t < 0.68) {
      // Explosive starry-eyed camera leap overshoot!
      final p = ((t - _climaxT) / (0.68 - _climaxT)).clamp(0.0, 1.0);
      final ease = Curves.easeOutCubic.transform(p);
      return _MascotPose(
        opacity: 1.0,
        dx: 0.0,
        dy: lerpDouble(22.0, -34.0, ease)!,
        scaleX: lerpDouble(0.62, 1.18, ease)!,
        scaleY: lerpDouble(1.30, 1.16, ease)!,
        rotation: lerpDouble(0.0, -0.11, ease)!,
        earLift: lerpDouble(-0.5, 1.1, ease)!,
        blink: 0.0,
      );
    }

    // Damped elastic cushion landing smoothly blended into cartoon idle bounce + happy blink
    final u = ((t - 0.68) / 0.16).clamp(0.0, 1.0);
    final decay = math.exp(-3.8 * u) * (1.0 - u);
    var dy = -34.0 * math.cos(u * math.pi * 1.5) * decay;
    var scaleX = 1.0 + 0.14 * math.cos(u * math.pi * 2.0) * decay;
    var scaleY = 1.0 + 0.18 * math.cos(u * math.pi * 1.5) * decay;
    var rotation = -0.03 - 0.08 * math.cos(u * math.pi * 1.5) * decay;
    var earLift = 0.8 * math.cos(u * math.pi * 1.5) * decay;
    var blink = 0.0;

    final idleBlend = ((t - 0.80) / 0.12).clamp(0.0, 1.0);
    if (idleBlend > 0.0) {
      final hop = math.sin(idlePhase * math.pi * 2.0).abs();
      final squash = math.sin(idlePhase * math.pi * 4.0) * 0.045;
      dy += idleBlend * (-hop * 12.0);
      scaleX += idleBlend * (-squash);
      scaleY += idleBlend * squash;
      rotation += idleBlend * (math.sin(idlePhase * math.pi * 2.0) * 0.055);
      earLift += idleBlend * (hop * 0.45);

      // Cute Duolingo happy eye-squeeze blink once per idle cycle (~0.52..0.64)
      if (idlePhase > 0.52 && idlePhase < 0.64) {
        final bp = (idlePhase - 0.52) / 0.12;
        blink = idleBlend * math.sin(bp * math.pi) * 0.92;
      }
    }

    return _MascotPose(
      opacity: 1.0,
      dx: 0.0,
      dy: dy,
      scaleX: scaleX,
      scaleY: scaleY,
      rotation: rotation,
      earLift: earLift,
      blink: blink,
    );
  }

  @override
  Widget build(BuildContext context) {
    _ensureInitialized();
    final revealCtrl = _revealCtrl!;
    final idleCtrl = _idleCtrl!;
    final hintCtrl = _hintCtrl!;
    final checkScale = _checkScale!;
    final titleFade = _titleFade!;
    final titleScale = _titleScale!;
    final amountProgress = _amountProgress!;
    final amountFade = _amountFade!;
    final amountPop = _amountPop!;
    final subtitleFade = _subtitleFade!;
    final subtitleSlide = _subtitleSlide!;
    final hintFade = _hintFade!;
    final hintSlide = _hintSlide!;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: Color(0xFF064E29),
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.of(context).pop(),
        child: Scaffold(
          backgroundColor: const Color(0xFF085C30),
          body: Stack(
            fit: StackFit.expand,
            alignment: Alignment.center,
            children: [
              // 1. Deep emerald radial backdrop with climax luminance bloom
              AnimatedBuilder(
                animation: revealCtrl,
                builder: (_, _) {
                  final climaxGlow =
                      ((revealCtrl.value - 0.48) / 0.16).clamp(0.0, 1.0);
                  return DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(0, -0.05),
                        radius: 1.02 + climaxGlow * 0.08,
                        colors: [
                          Color.lerp(
                            const Color(0xFF138B47),
                            const Color(0xFF1DB45B),
                            climaxGlow,
                          )!,
                          const Color(0xFF0E763D),
                          const Color(0xFF064C27),
                        ],
                        stops: const [0.0, 0.56, 1.0],
                      ),
                    ),
                  );
                },
              ),

              // 2. Rotating sunburst rays ramping into climax
              IgnorePointer(
                child: AnimatedBuilder(
                  animation: Listenable.merge([revealCtrl, idleCtrl]),
                  builder: (_, _) {
                    final t = revealCtrl.value;
                    final rayAlpha = t < _climaxT
                        ? lerpDouble(0.015, 0.035, t / _climaxT)!
                        : lerpDouble(
                            0.10,
                            0.055,
                            ((t - _climaxT) / 0.25).clamp(0.0, 1.0),
                          )!;
                    return CustomPaint(
                      painter: _SunburstRaysPainter(
                        rotationOffset: idleCtrl.value * math.pi * 0.16,
                        opacity: rayAlpha,
                      ),
                    );
                  },
                ),
              ),

              // 3. Stage 1-4 Figma 08E Duolingo Launch Backdrop
              //    (cloud portal, solo rocket contrail, speed streaks,
              //     descending Medali Bintang, volumetric column, fluffy cloud
              //     wipe bands, & dual expanding shockwaves)
              IgnorePointer(
                child: AnimatedBuilder(
                  animation: revealCtrl,
                  builder: (_, _) => CustomPaint(
                    painter: _DuolingoLaunchBackdropPainter(
                      t: revealCtrl.value,
                    ),
                  ),
                ),
              ),

              // 4. Perfectly Centered Foreground Content
              Positioned.fill(
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(26, 20, 26, 26),
                    child: SizedBox.expand(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const SizedBox(height: 16),

                          // Top elastic lime checkmark badge
                          ScaleTransition(
                            scale: checkScale,
                            child: Container(
                              width: 58,
                              height: 58,
                              decoration: BoxDecoration(
                                color: SakuColors.lime,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: SakuColors.lime.withValues(
                                      alpha: 0.44,
                                    ),
                                    blurRadius: 26,
                                    spreadRadius: 2,
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.check_rounded,
                                size: 30,
                                color: SakuColors.onRupi,
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),

                          // Bold celebration title
                          FadeTransition(
                            opacity: titleFade,
                            child: ScaleTransition(
                              scale: titleScale,
                              child: Text(
                                widget.title,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 23,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.4,
                                ),
                              ),
                            ),
                          ),

                          const Spacer(),

                          // Centerpiece Interactive Rupi Mascot (Rive + Vector Rig)
                          // Tapping directly on Rupi after climax triggers an extra
                          // playful hop + sparkle burst without closing the overlay!
                          SizedBox(
                            width: 264,
                            height: 215,
                            child: AnimatedBuilder(
                              animation: Listenable.merge([
                                revealCtrl,
                                idleCtrl,
                              ]),
                              builder: (_, _) {
                                final t = revealCtrl.value;
                                final idlePhase = idleCtrl.value;
                                final isStarry = t >= _climaxT;
                                final heroAuraAlpha =
                                    ((t - _climaxT) / 0.14).clamp(0.0, 1.0);
                                final pose = _computeMascotPose(t, idlePhase);

                                return Stack(
                                  alignment: Alignment.center,
                                  clipBehavior: Clip.none,
                                  children: [
                                    // Blazing golden hero aura + rising gold orbs + sparkles
                                    if (heroAuraAlpha > 0.0)
                                      IgnorePointer(
                                        child: Opacity(
                                          opacity: heroAuraAlpha,
                                          child: CustomPaint(
                                            size: const Size(264, 215),
                                            painter:
                                                _HeroAuraAndSparklesPainter(
                                                  phase: idlePhase,
                                                ),
                                          ),
                                        ),
                                      ),
                                    // Articulated interactive Rupi mascot
                                    Opacity(
                                      opacity: pose.opacity,
                                      child: Transform.translate(
                                        offset: Offset(pose.dx, pose.dy),
                                        child: Transform.rotate(
                                          angle: pose.rotation,
                                          child: Transform(
                                            alignment: Alignment.center,
                                            transform: Matrix4.diagonal3Values(
                                              pose.scaleX,
                                              pose.scaleY,
                                              1.0,
                                            ),
                                            child: RupiInteractiveMascot(
                                              width: 210,
                                              height: 184,
                                              isStarry: isStarry,
                                              mood: isStarry
                                                  ? RupiMood.celebrating
                                                  : RupiMood.happy,
                                              interactive: t >= 0.80,
                                              enableAutoBlink: false,
                                              externalPhase: idlePhase,
                                              externalEarLift: pose.earLift,
                                              externalBlink: pose.blink,
                                              controller: _mascotCtrl,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Synchronized Rolling Rupiah Counter
                          FadeTransition(
                            opacity: amountFade,
                            child: ScaleTransition(
                              scale: amountPop,
                              child: AnimatedBuilder(
                                animation: amountProgress,
                                builder: (_, _) {
                                  final currentVal =
                                      widget.amount * amountProgress.value;
                                  return FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      _formatAmount(currentVal),
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 38,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -1.1,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),

                          // Subtitle
                          FadeTransition(
                            opacity: subtitleFade,
                            child: SlideTransition(
                              position: subtitleSlide,
                              child: SizedBox(
                                width: double.infinity,
                                child: Text(
                                  widget.subtitle,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.88),
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),

                          const Spacer(),

                          // Revealed ONLY after all entrance animations complete
                          AnimatedBuilder(
                            animation: Listenable.merge([hintCtrl, idleCtrl]),
                            builder: (_, child) {
                              final baseOpacity = hintFade.value;
                              final pulse = baseOpacity >= 0.99
                                  ? 0.70 +
                                        0.30 *
                                            math.sin(
                                              idleCtrl.value * math.pi * 2.0,
                                            ).abs()
                                  : 1.0;
                              return Opacity(
                                opacity: (baseOpacity * pulse).clamp(0.0, 1.0),
                                child: SlideTransition(
                                  position: hintSlide,
                                  child: child,
                                ),
                              );
                            },
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Text(
                                widget.buttonLabel,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.86),
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.1,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // 5. Climax white-gold bloom flash right at t = 0.56
              IgnorePointer(
                child: AnimatedBuilder(
                  animation: revealCtrl,
                  builder: (_, _) {
                    final t = revealCtrl.value;
                    if (t < 0.50 || t > 0.65) return const SizedBox.shrink();
                    final flash = t < _climaxT
                        ? ((t - 0.50) / (_climaxT - 0.50)) * 0.44
                        : (1.0 - ((t - _climaxT) / (0.65 - _climaxT))) * 0.44;
                    return ColoredBox(
                      color: const Color(
                        0xFFFFF8CC,
                      ).withValues(alpha: flash.clamp(0.0, 0.46)),
                    );
                  },
                ),
              ),

              // 6. Confetti explosion triggered right at the climax pop
              if (_climaxTriggered)
                const Positioned.fill(
                  child: ConfettiBurst(
                    particleCount: 105,
                    duration: Duration(milliseconds: 4400),
                    originFraction: Offset(0.5, 0.44),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MascotPose {
  const _MascotPose({
    required this.opacity,
    required this.dx,
    required this.dy,
    required this.scaleX,
    required this.scaleY,
    required this.rotation,
    required this.earLift,
    required this.blink,
  });

  final double opacity;
  final double dx;
  final double dy;
  final double scaleX;
  final double scaleY;
  final double rotation;
  final double earLift;
  final double blink;
}

class _SunburstRaysPainter extends CustomPainter {
  const _SunburstRaysPainter({
    required this.rotationOffset,
    required this.opacity,
  });

  final double rotationOffset;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.45);
    final radius = math.sqrt(
      size.width * size.width + size.height * size.height,
    );
    const rayCount = 12;
    final step = (math.pi * 2) / rayCount;
    final rayWidth = step * 0.34;

    final paint = Paint()
      ..color = Colors.white.withValues(alpha: opacity)
      ..style = PaintingStyle.fill;

    for (var i = 0; i < rayCount; i++) {
      final startAngle = (i * step) + rotationOffset;
      final path = Path()
        ..moveTo(center.dx, center.dy)
        ..lineTo(
          center.dx + math.cos(startAngle) * radius,
          center.dy + math.sin(startAngle) * radius,
        )
        ..lineTo(
          center.dx + math.cos(startAngle + rayWidth) * radius,
          center.dy + math.sin(startAngle + rayWidth) * radius,
        )
        ..close();
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SunburstRaysPainter oldDelegate) {
    return oldDelegate.rotationOffset != rotationOffset ||
        oldDelegate.opacity != opacity;
  }
}

/// Paints all Figma 08E Duolingo-inspired launch layers:
/// - Seamless scalloped mint cloud portal parting outward
/// - Solo rocket contrail beam + spinning 4-point star
/// - Diagonal golden/lime flight speed streaks
/// - Descending spinning Medali Bintang diving into squashed Rupi
/// - Volumetric golden light beam + 3 sculpted fluffy cloud wipe bands
/// - Dual expanding lime/gold shockwave rings
class _DuolingoLaunchBackdropPainter extends CustomPainter {
  const _DuolingoLaunchBackdropPainter({required this.t});

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width * 0.5;
    final cy = size.height * 0.45;

    // A. Seamless Scalloped Cloud Portal Ring (0.00 -> 0.36)
    if (t < 0.38) {
      final part = ((t - 0.16) / 0.22).clamp(0.0, 1.0);
      final easePart = Curves.easeInCubic.transform(part);
      final portalAlpha = (1.0 - easePart).clamp(0.0, 1.0);
      final ringRadius =
          lerpDouble(size.width * 0.36, size.width * 0.82, easePart)!;
      final dropY = easePart * size.height * 0.24;

      // Single saveLayer avoids overlapping Venn-diagram circle seams!
      canvas.saveLayer(
        Offset.zero & size,
        Paint()..color = Colors.white.withValues(alpha: 0.30 * portalAlpha),
      );
      final cloudPaint = Paint()..color = const Color(0xFFC6F9DC);
      const puffCount = 14;
      for (var i = 0; i < puffCount; i++) {
        final angle = (i / puffCount) * math.pi * 2.0 + part * 0.38;
        final px = cx + math.cos(angle) * ringRadius;
        final py = cy + dropY + math.sin(angle) * ringRadius;
        final r = size.width * (i.isEven ? 0.15 : 0.125);
        canvas.drawCircle(Offset(px, py), r, cloudPaint);
      }
      canvas.restore();
    }

    // B. Solo Tapered Rocket Contrail + Spinning 4-Point Star (0.01 -> 0.23)
    if (t >= 0.01 && t <= 0.25) {
      final shoot = ((t - 0.01) / 0.15).clamp(0.0, 1.0);
      final fade = 1.0 - ((t - 0.16) / 0.09).clamp(0.0, 1.0);
      final tipY = lerpDouble(
        size.height * 0.96,
        cy - 22,
        Curves.easeOutCubic.transform(shoot),
      )!;
      final baseHalfWidth = lerpDouble(26.0, 7.0, shoot)!;

      final beamPath = Path()
        ..moveTo(cx, tipY)
        ..lineTo(cx - baseHalfWidth, size.height)
        ..lineTo(cx + baseHalfWidth, size.height)
        ..close();

      final beamPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.94 * fade),
            SakuColors.lime.withValues(alpha: 0.58 * fade),
            Colors.white.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTRB(cx - 30, tipY, cx + 30, size.height));
      canvas.drawPath(beamPath, beamPaint);

      final starR = lerpDouble(10.0, 24.0, math.sin(shoot * math.pi))! * fade;
      if (starR > 1.0) {
        canvas.save();
        canvas.translate(cx, tipY);
        canvas.rotate(shoot * math.pi * 1.3);
        _drawFourPointStar(
          canvas,
          Offset.zero,
          starR,
          Colors.white.withValues(alpha: 0.96 * fade),
        );
        canvas.restore();
      }
    }

    // C. Diagonal Golden-Lime Speed Streaks (0.16 -> 0.40)
    if (t >= 0.16 && t <= 0.40) {
      final p = ((t - 0.16) / 0.24).clamp(0.0, 1.0);
      final streakAlpha = math.sin(p * math.pi).clamp(0.0, 1.0);
      final streaks = <(double, double, double, Color)>[
        (0.16, 0.20, 78.0, const Color(0xFFFFE14D)),
        (0.84, 0.26, 88.0, SakuColors.lime),
        (0.24, 0.64, 64.0, Colors.white),
        (0.78, 0.68, 72.0, const Color(0xFFFFE14D)),
        (0.54, 0.15, 58.0, SakuColors.lime),
      ];
      for (final (xf, yf, len, color) in streaks) {
        final sx = size.width * xf - (p * 42.0);
        final sy = size.height * yf + (p * 125.0);
        final paint = Paint()
          ..color = color.withValues(alpha: 0.60 * streakAlpha)
          ..strokeWidth = 3.4
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(
          Offset(sx, sy),
          Offset(sx + len * 0.36, sy - len),
          paint,
        );
      }
    }

    // D. Descending Spinning Golden Star Medallion ("Medali Bintang", 0.28 -> 0.56)
    if (t >= 0.28 && t <= 0.56) {
      final swoop = ((t - 0.28) / 0.17).clamp(0.0, 1.0);
      final dive = ((t - 0.47) / 0.09).clamp(0.0, 1.0);
      final easeSwoop = Curves.easeOutBack.transform(swoop);
      final easeDive = Curves.easeInCubic.transform(dive);

      final mx = cx + lerpDouble(size.width * 0.42, 0.0, easeSwoop)!;
      final hoverY = cy - 122.0;
      final my = dive <= 0
          ? lerpDouble(cy - 240.0, hoverY, easeSwoop)!
          : lerpDouble(hoverY, cy + 8.0, easeDive)!;
      final mScale = dive <= 0
          ? lerpDouble(0.25, 1.08, easeSwoop)!
          : lerpDouble(1.08, 0.18, easeDive)!;
      final mAlpha = ((swoop * 3.0).clamp(0.0, 1.0)) * (1.0 - easeDive);
      final mRot = lerpDouble(-3.2, 0.2, swoop)! + (easeDive * 2.4);

      if (mAlpha > 0.02) {
        canvas.save();
        canvas.translate(mx, my);
        canvas.rotate(mRot);
        canvas.scale(mScale);

        // Outer lime-gold gradient ring
        final outerR = 46.0;
        canvas.drawCircle(
          Offset.zero,
          outerR,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                const Color(0xFFFFEB6B).withValues(alpha: mAlpha),
                SakuColors.lime.withValues(alpha: mAlpha),
              ],
            ).createShader(Rect.fromCircle(center: Offset.zero, radius: outerR)),
        );
        canvas.drawCircle(
          Offset.zero,
          outerR,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.90 * mAlpha)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.5,
        );
        canvas.drawCircle(
          Offset.zero,
          34.0,
          Paint()..color = const Color(0xFF1CAD5C).withValues(alpha: mAlpha),
        );
        _drawFourPointStar(
          canvas,
          Offset.zero,
          21.0,
          const Color(0xFFFFF5B8).withValues(alpha: mAlpha),
        );
        canvas.restore();
      }
    }

    // E. Volumetric Golden Light Column + 3 Sculpted Fluffy Cloud Bands (0.40 -> 0.66)
    if (t >= 0.40 && t <= 0.66) {
      final build = ((t - 0.40) / 0.16).clamp(0.0, 1.0);
      final clear = ((t - 0.56) / 0.10).clamp(0.0, 1.0);
      final alpha = build * (1.0 - Curves.easeInCubic.transform(clear));
      final colWidth =
          lerpDouble(size.width * 0.24, size.width * 0.80, build)! +
          (clear * size.width * 0.26);

      final rect = Rect.fromCenter(
        center: Offset(cx, cy),
        width: colWidth,
        height: size.height * 0.90,
      );
      final colPaint = Paint()
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 28)
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.0),
            const Color(0xFFFFF6B3).withValues(alpha: 0.58 * alpha),
            Colors.white.withValues(alpha: 0.82 * alpha),
            SakuColors.lime.withValues(alpha: 0.36 * alpha),
            Colors.white.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.25, 0.50, 0.78, 1.0],
        ).createShader(rect);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(colWidth * 0.45)),
        colPaint,
      );

      // 3 sculpted fluffy mint cloud bands sweeping left/right at climax
      final bandYs = [0.31, 0.46, 0.61];
      for (var b = 0; b < 3; b++) {
        final dir = b.isEven ? -1.0 : 1.0;
        final baseY = size.height * bandYs[b] - (build * 24.0) - (clear * 82.0);
        final spreadX = clear * dir * 135.0;
        final bandW = size.width * (0.76 - b * 0.06);
        _drawFluffyCloudBand(
          canvas,
          center: Offset(cx + spreadX, baseY),
          width: bandW,
          alpha: alpha,
        );
      }
    }

    // F. Dual Expanding Climax Shockwave Rings (0.56 -> 0.84)
    if (t >= 0.56 && t <= 0.85) {
      final p = ((t - 0.56) / 0.29).clamp(0.0, 1.0);
      final ease = Curves.easeOutCubic.transform(p);
      final fade = (1.0 - p).clamp(0.0, 1.0);

      canvas.drawCircle(
        Offset(cx, cy),
        lerpDouble(26.0, size.width * 0.64, ease)!,
        Paint()
          ..color = SakuColors.lime.withValues(alpha: 0.72 * fade)
          ..style = PaintingStyle.stroke
          ..strokeWidth = lerpDouble(11.0, 1.0, ease)!,
      );
      canvas.drawCircle(
        Offset(cx, cy),
        lerpDouble(18.0, size.width * 0.48, ease)!,
        Paint()
          ..color = const Color(0xFFFFE866).withValues(alpha: 0.60 * fade)
          ..style = PaintingStyle.stroke
          ..strokeWidth = lerpDouble(6.5, 0.5, ease)!,
      );
    }
  }

  void _drawFluffyCloudBand(
    Canvas canvas, {
    required Offset center,
    required double width,
    required double alpha,
  }) {
    final left = center.dx - width * 0.5;
    final y = center.dy;
    canvas.saveLayer(
      Rect.fromCenter(center: center, width: width + 40, height: 90),
      Paint()..color = Colors.white.withValues(alpha: 0.62 * alpha),
    );
    final fill = Paint()..color = const Color(0xFFE5FFF0);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left + 14, y + 6, width - 28, 22),
        const Radius.circular(11),
      ),
      fill,
    );
    final puffs = <(double, double, double)>[
      (0.14, 4.0, 20.0),
      (0.34, -4.0, 27.0),
      (0.54, -8.0, 30.0),
      (0.74, -2.0, 24.0),
      (0.88, 6.0, 18.0),
    ];
    for (final (xf, dy, r) in puffs) {
      canvas.drawCircle(Offset(left + width * xf, y + dy), r, fill);
    }
    canvas.restore();
  }

  void _drawFourPointStar(
    Canvas canvas,
    Offset pos,
    double r,
    Color color,
  ) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final path = Path()
      ..moveTo(pos.dx, pos.dy - r)
      ..quadraticBezierTo(pos.dx, pos.dy, pos.dx + r, pos.dy)
      ..quadraticBezierTo(pos.dx, pos.dy, pos.dx, pos.dy + r)
      ..quadraticBezierTo(pos.dx, pos.dy, pos.dx - r, pos.dy)
      ..quadraticBezierTo(pos.dx, pos.dy, pos.dx, pos.dy - r)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _DuolingoLaunchBackdropPainter oldDelegate) {
    return oldDelegate.t != t;
  }
}

/// Blazing golden Duolingo-style hero aura, subtle glowing energy cape flare,
/// drifting gold micro-orbs, and twinkling 4-point sparkle stars around Rupi.
class _HeroAuraAndSparklesPainter extends CustomPainter {
  const _HeroAuraAndSparklesPainter({required this.phase});

  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.52);
    final breathe = 0.94 + 0.08 * math.sin(phase * math.pi * 2.0);

    // 1. Warm blazing golden radial aura behind Rupi
    final auraRadius = 108.0 * breathe;
    final auraPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFFFFEB70).withValues(alpha: 0.44),
          SakuColors.lime.withValues(alpha: 0.24),
          Colors.transparent,
        ],
        stops: const [0.0, 0.52, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: auraRadius));
    canvas.drawCircle(center, auraRadius, auraPaint);

    // 2. Subtle golden triangular energy cape-flare fanning behind Rupi
    final flarePath = Path()
      ..moveTo(center.dx, center.dy - 14)
      ..lineTo(center.dx - 104 * breathe, center.dy + 66)
      ..quadraticBezierTo(
        center.dx,
        center.dy + 96,
        center.dx + 104 * breathe,
        center.dy + 66,
      )
      ..close();
    final flarePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          const Color(0xFFFFE55C).withValues(alpha: 0.32),
          SakuColors.lime.withValues(alpha: 0.0),
        ],
      ).createShader(
        Rect.fromLTRB(
          center.dx - 112,
          center.dy - 20,
          center.dx + 112,
          center.dy + 98,
        ),
      );
    canvas.drawPath(flarePath, flarePaint);

    // 3. Rising warm-gold micro-orbs floating gently upward around Rupi
    final orbs = <(double, double, double, double)>[
      (0.14, 0.88, 4.2, 0.00),
      (0.86, 0.84, 4.6, 0.22),
      (0.28, 0.92, 3.4, 0.48),
      (0.72, 0.90, 3.6, 0.67),
      (0.08, 0.58, 3.2, 0.83),
      (0.92, 0.54, 3.8, 0.36),
    ];
    for (final (xf, yf, r, offset) in orbs) {
      final p = (phase + offset) % 1.0;
      final orbY = size.height * yf - (p * 62.0);
      final orbX = size.width * xf + math.sin(p * math.pi * 2.0) * 6.0;
      final alpha = math.sin(p * math.pi).clamp(0.0, 1.0) * 0.82;
      canvas.drawCircle(
        Offset(orbX, orbY),
        r,
        Paint()..color = const Color(0xFFFFE866).withValues(alpha: alpha),
      );
    }

    // 4. Twinkling 4-point sparkle stars orbiting Rupi
    final stars = <(Offset, double, Color, double)>[
      (
        Offset(size.width * 0.12, size.height * 0.24),
        10.0,
        SakuColors.lime,
        0.0,
      ),
      (Offset(size.width * 0.88, size.height * 0.20), 11.5, Colors.white, 0.32),
      (
        Offset(size.width * 0.08, size.height * 0.68),
        8.5,
        const Color(0xFFFFD84D),
        0.64,
      ),
      (
        Offset(size.width * 0.90, size.height * 0.66),
        12.0,
        const Color(0xFFFFD84D),
        0.18,
      ),
      (Offset(size.width * 0.24, size.height * 0.10), 7.0, Colors.white, 0.80),
      (
        Offset(size.width * 0.78, size.height * 0.84),
        7.5,
        const Color(0xFF56CCF2),
        0.50,
      ),
    ];

    for (final (pos, baseR, color, offset) in stars) {
      final wave = math.sin(((phase + offset) % 1.0) * math.pi * 2.0);
      final pulse = 0.60 + (0.40 * wave.abs());
      final r = baseR * pulse;
      final driftPos = pos + Offset(0, wave * 3.5);
      final paint = Paint()
        ..color = color.withValues(alpha: 0.62 + (0.38 * pulse))
        ..style = PaintingStyle.fill;

      final path = Path()
        ..moveTo(driftPos.dx, driftPos.dy - r)
        ..quadraticBezierTo(driftPos.dx, driftPos.dy, driftPos.dx + r, driftPos.dy)
        ..quadraticBezierTo(driftPos.dx, driftPos.dy, driftPos.dx, driftPos.dy + r)
        ..quadraticBezierTo(driftPos.dx, driftPos.dy, driftPos.dx - r, driftPos.dy)
        ..quadraticBezierTo(driftPos.dx, driftPos.dy, driftPos.dx, driftPos.dy - r)
        ..close();
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _HeroAuraAndSparklesPainter oldDelegate) {
    return oldDelegate.phase != phase;
  }
}
