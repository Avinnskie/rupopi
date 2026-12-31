import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:rive/rive.dart' as rive;
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/rive_runtime_service.dart';
import 'package:sakuflow/src/lib/rupopi_assets.dart';
import 'package:sakuflow/src/lib/sound_feedback_service.dart';

/// Emotional/contextual state reflected by Rupi's eyes, cheeks, mouth, and ears.
enum RupiMood {
  happy,
  celebrating,
  cautious,
  shy,
  chilly,
  sleepy,
  proud,
  wink,
}

extension RupiMoodX on RupiMood {
  String get label => switch (this) {
        RupiMood.happy => 'Senang',
        RupiMood.celebrating => 'Berbinar',
        RupiMood.cautious => 'Waspada',
        RupiMood.shy => 'Malu',
        RupiMood.chilly => 'Dingin',
        RupiMood.sleepy => 'Ngantuk',
        RupiMood.proud => 'Keren',
        RupiMood.wink => 'Usil',
      };
}

/// Optional controller allowing parent widgets to trigger Rupi actions
/// programmatically (e.g. celebratory jump, blink, or gaze direction).
class RupiMascotController extends ChangeNotifier {
  int _jumpCounter = 0;
  int _celebrateCounter = 0;
  int _blinkCounter = 0;
  Offset? _overrideLook;

  int get jumpCounter => _jumpCounter;
  int get celebrateCounter => _celebrateCounter;
  int get blinkCounter => _blinkCounter;
  Offset? get overrideLook => _overrideLook;

  void jump() {
    _jumpCounter++;
    notifyListeners();
  }

  void celebrate() {
    _celebrateCounter++;
    notifyListeners();
  }

  void blink() {
    _blinkCounter++;
    notifyListeners();
  }

  /// Normalized gaze offset where `dx` and `dy` are in `[-1.0, 1.0]`.
  void setLook(Offset? normalizedLook) {
    _overrideLook = normalizedLook;
    notifyListeners();
  }
}

/// Interactive Rupi mascot powered by **Rive (`rive: ^0.14.11`)** with automatic
/// Data Binding (`ViewModelInstance`: `isStarry`, `isShy`, `isPressed`, `mood`,
/// `lookX`, `lookY`, `jump`, `celebrate`) when `assets/rive/rupi_mascot.riv` is
/// bundled — seamlessly falling back to an exact Figma-geometry articulated
/// interactive vector rig with live finger eye-tracking, press squish,
/// tap-to-jump starry sparkle burst, ear flutter, natural blinking, and privacy
/// peek-a-boo mode.
class RupiInteractiveMascot extends StatefulWidget {
  const RupiInteractiveMascot({
    super.key,
    required this.width,
    required this.height,
    this.isStarry = false,
    this.isShy = false,
    this.mood = RupiMood.happy,
    this.interactive = true,
    this.enableSound = true,
    this.enableAutoBlink = true,
    this.externalPhase = 0.0,
    this.externalEarLift = 0.0,
    this.externalBlink = 0.0,
    this.riveAssetPath = RupopiAssets.riveMascot,
    this.controller,
    this.onPoke,
  });

  final double width;
  final double height;
  final bool isStarry;
  final bool isShy;
  final RupiMood mood;
  final bool interactive;
  final bool enableSound;
  final bool enableAutoBlink;

  /// Optional continuous 0..1 phase from a parent animation (e.g. celebration
  /// overlay) to drive continuous star-pupil shimmer & ear sway without adding
  /// extra tickers.
  final double externalPhase;

  /// Optional follow-through banknote ear lift offset (-1..1).
  final double externalEarLift;

  /// Optional external blink closure amount (0 = open, 1 = happily squeezed shut).
  final double externalBlink;

  final String riveAssetPath;
  final RupiMascotController? controller;
  final VoidCallback? onPoke;

  @override
  State<RupiInteractiveMascot> createState() => _RupiInteractiveMascotState();
}

class _RupiInteractiveMascotState extends State<RupiInteractiveMascot>
    with TickerProviderStateMixin {
  AnimationController? _jumpCtrl;
  AnimationController? _squishCtrl;
  AnimationController? _blinkCtrl;
  AnimationController? _lookCtrl;

  Timer? _autoBlinkTimer;
  Timer? _starFlashTimer;

  Offset _lookFrom = Offset.zero;
  Offset _lookTarget = Offset.zero;
  Offset _currentLook = Offset.zero;
  bool _isPressed = false;
  bool _tempStarry = false;

  // Rive runtime state (supports both Rive 0.14 ViewModel Data Binding and
  // classic State Machine inputs seamlessly)
  bool _useRive = false;
  rive.FileLoader? _fileLoader;
  rive.ViewModelInstance? _boundVmi;
  rive.StateMachine? _boundStateMachine;
  Offset? _lastExternalLook;

  int _lastJumpCounter = 0;
  int _lastCelebrateCounter = 0;
  int _lastBlinkCounter = 0;

  void _ensureInitialized() {
    if (_jumpCtrl != null) return;

    _jumpCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 720),
    );
    _squishCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 160),
    );
    _blinkCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    );
    _lookCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..addListener(_onLookTick);

    widget.controller?.addListener(_onExternalController);
    _syncControllerCounters();

    if (widget.enableAutoBlink) {
      _startAutoBlinkTimer();
    }
    if (widget.riveAssetPath == RupopiAssets.riveMascot &&
        RiveRuntimeService.isDefaultMascotReadySync) {
      _fileLoader = rive.FileLoader.fromAsset(
        widget.riveAssetPath,
        riveFactory: rive.Factory.flutter,
      );
      _useRive = true;
    } else {
      _probeRiveAsset();
    }
  }

  Future<void> _probeRiveAsset() async {
    final available = await RiveRuntimeService.isMascotRiveAvailable(
      assetPath: widget.riveAssetPath,
    );
    if (!mounted || !available) return;
    _fileLoader = rive.FileLoader.fromAsset(
      widget.riveAssetPath,
      riveFactory: rive.Factory.flutter,
    );
    setState(() => _useRive = true);
  }

  void _startAutoBlinkTimer() {
    _autoBlinkTimer?.cancel();
    _autoBlinkTimer = Timer.periodic(
      const Duration(milliseconds: 3700),
      (_) {
        if (!mounted || widget.isShy) return;
        _triggerBlink();
      },
    );
  }

  void _syncControllerCounters() {
    final c = widget.controller;
    if (c == null) return;
    _lastJumpCounter = c.jumpCounter;
    _lastCelebrateCounter = c.celebrateCounter;
    _lastBlinkCounter = c.blinkCounter;
  }

  void _onExternalController() {
    final c = widget.controller;
    if (c == null || !mounted) return;
    if (c.jumpCounter != _lastJumpCounter) {
      _lastJumpCounter = c.jumpCounter;
      _triggerJump(playAudio: false);
    }
    if (c.celebrateCounter != _lastCelebrateCounter) {
      _lastCelebrateCounter = c.celebrateCounter;
      _triggerCelebrate();
    }
    if (c.blinkCounter != _lastBlinkCounter) {
      _lastBlinkCounter = c.blinkCounter;
      _triggerBlink();
    }
    if (c.overrideLook != _lastExternalLook) {
      _lastExternalLook = c.overrideLook;
      _animateLookTo(c.overrideLook ?? Offset.zero);
    }
  }

  void _onLookTick() {
    final t = Curves.easeOutCubic.transform(_lookCtrl!.value);
    _currentLook = Offset(
      lerpDouble(_lookFrom.dx, _lookTarget.dx, t)!,
      lerpDouble(_lookFrom.dy, _lookTarget.dy, t)!,
    );
    _syncRiveViewModel();
  }

  void _animateLookTo(Offset target) {
    final clamped = Offset(
      target.dx.clamp(-1.0, 1.0),
      target.dy.clamp(-1.0, 1.0),
    );
    _lookFrom = _currentLook;
    _lookTarget = clamped;
    _lookCtrl?.forward(from: 0);
  }

  void _triggerBlink() {
    if (_blinkCtrl == null || _blinkCtrl!.isAnimating) return;
    _blinkCtrl!.forward(from: 0);
  }

  void _triggerJump({bool playAudio = true}) {
    _jumpCtrl?.forward(from: 0);
    _boundVmi?.trigger('jump')?.trigger();
    _boundStateMachine?.trigger('jump')?.fire();

    if (playAudio && widget.enableSound) {
      SoundFeedbackService.playRupi();
    } else if (playAudio) {
      try {
        HapticFeedback.lightImpact();
      } catch (_) {}
    }

    if (!widget.isStarry && !widget.isShy) {
      _starFlashTimer?.cancel();
      if (mounted) {
        setState(() => _tempStarry = true);
      }
      _starFlashTimer = Timer(const Duration(milliseconds: 950), () {
        if (mounted) {
          setState(() => _tempStarry = false);
        }
      });
    }
    _syncRiveViewModel();
  }

  void _triggerCelebrate() {
    _jumpCtrl?.forward(from: 0);
    _boundVmi?.trigger('celebrate')?.trigger();
    _boundStateMachine?.trigger('celebrate')?.fire();
    _syncRiveViewModel();
  }

  void _syncRiveViewModel() {
    final effectiveMood = widget.isShy ? RupiMood.shy : widget.mood;
    final starry = widget.isStarry || _tempStarry;
    final moodNum = effectiveMood.index.toDouble();
    final lookX = _currentLook.dx * 100.0;
    final lookY = _currentLook.dy * 100.0;
    final earLift = (widget.externalEarLift * 100.0).clamp(-100.0, 100.0);

    final vmi = _boundVmi;
    if (vmi != null) {
      vmi.boolean('isStarry')?.value = starry;
      vmi.boolean('isShy')?.value = widget.isShy;
      vmi.boolean('isPressed')?.value = _isPressed;
      vmi.number('mood')?.value = moodNum;
      vmi.number('lookX')?.value = lookX;
      vmi.number('lookY')?.value = lookY;
      vmi.number('earLift')?.value = earLift;
    }

    final sm = _boundStateMachine;
    if (sm != null) {
      sm.boolean('isStarry')?.value = starry;
      sm.boolean('isShy')?.value = widget.isShy;
      sm.boolean('isPressed')?.value = _isPressed;
      sm.number('mood')?.value = moodNum;
      sm.number('lookX')?.value = lookX;
      sm.number('lookY')?.value = lookY;
      sm.number('earLift')?.value = earLift;
    }
  }

  Offset _localToNormalizedLook(Offset localPosition) {
    final cx = widget.width * 0.5;
    final cy = widget.height * 0.58;
    if (cx <= 0 || cy <= 0) return Offset.zero;
    return Offset(
      ((localPosition.dx - cx) / cx).clamp(-1.0, 1.0),
      ((localPosition.dy - cy) / cy).clamp(-1.0, 1.0),
    );
  }

  void _handlePointerDown(TapDownDetails details) {
    if (!widget.interactive) return;
    _isPressed = true;
    if (widget.enableSound) unawaited(SoundFeedbackService.prepareRupi());
    _squishCtrl?.forward();
    _animateLookTo(_localToNormalizedLook(details.localPosition));
    _syncRiveViewModel();
  }

  void _handleTap() {
    if (!widget.interactive) return;
    _isPressed = false;
    _squishCtrl?.reverse();
    _triggerJump(playAudio: true);
    widget.onPoke?.call();
    _animateLookTo(Offset.zero);
  }

  void _handleTapCancel() {
    if (!widget.interactive) return;
    _isPressed = false;
    _squishCtrl?.reverse();
    _animateLookTo(Offset.zero);
    _syncRiveViewModel();
  }

  void _handlePanUpdate(DragUpdateDetails details) {
    if (!widget.interactive) return;
    _isPressed = true;
    if ((_squishCtrl?.value ?? 0) < 0.7) {
      _squishCtrl?.forward();
    }
    _animateLookTo(_localToNormalizedLook(details.localPosition));
  }

  void _handlePanEnd(DragEndDetails _) {
    if (!widget.interactive) return;
    _isPressed = false;
    _squishCtrl?.reverse();
    _triggerJump(playAudio: true);
    _animateLookTo(Offset.zero);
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

  @override
  void didUpdateWidget(covariant RupiInteractiveMascot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.removeListener(_onExternalController);
      widget.controller?.addListener(_onExternalController);
      _syncControllerCounters();
    }
    if (oldWidget.enableAutoBlink != widget.enableAutoBlink) {
      if (widget.enableAutoBlink) {
        _startAutoBlinkTimer();
      } else {
        _autoBlinkTimer?.cancel();
      }
    }
    if (oldWidget.isShy != widget.isShy && !widget.isShy) {
      _triggerBlink();
    }
    _syncRiveViewModel();
  }

  @override
  void dispose() {
    _autoBlinkTimer?.cancel();
    _starFlashTimer?.cancel();
    widget.controller?.removeListener(_onExternalController);
    _jumpCtrl?.dispose();
    _squishCtrl?.dispose();
    _blinkCtrl?.dispose();
    _lookCtrl?.dispose();
    _fileLoader?.dispose();
    super.dispose();
  }

  Widget _buildRiveCanvas() {
    final loader = _fileLoader!;
    return rive.RiveWidgetBuilder(
      fileLoader: loader,
      artboardSelector: const rive.ArtboardDefault(),
      stateMachineSelector: const rive.StateMachineDefault(),
      dataBind: rive.DataBind.auto(),
      onLoaded: (loaded) {
        _boundVmi = loaded.viewModelInstance;
        _boundStateMachine = loaded.controller.stateMachine;
        _syncRiveViewModel();
      },
      builder: (context, state) {
        return switch (state) {
          rive.RiveLoaded() => rive.RiveWidget(
              controller: state.controller,
              fit: rive.Fit.contain,
            ),
          rive.RiveLoading() || rive.RiveFailed() => _buildInteractiveVectorRig(),
        };
      },
    );
  }

  Widget _buildInteractiveVectorRig() {
    final jumpCtrl = _jumpCtrl!;
    final squishCtrl = _squishCtrl!;
    final blinkCtrl = _blinkCtrl!;
    final lookCtrl = _lookCtrl!;

    return AnimatedBuilder(
      animation: Listenable.merge([jumpCtrl, squishCtrl, blinkCtrl, lookCtrl]),
      builder: (_, _) {
        final j = jumpCtrl.value;
        final sq = Curves.easeOutCubic.transform(squishCtrl.value);

        // Jump physics: anticipation -> buoyant hop -> plump landing settle
        double jumpDy = 0.0;
        double jumpSx = 1.0;
        double jumpSy = 1.0;
        double jumpRot = 0.0;
        double jumpEarLift = 0.0;
        double pokeSparkle = 0.0;

        if (j > 0.0 && j < 1.0) {
          if (j < 0.16) {
            final p = j / 0.16;
            jumpDy = lerpDouble(0.0, 6.0, p)!;
            jumpSx = lerpDouble(1.0, 1.14, p)!;
            jumpSy = lerpDouble(1.0, 0.86, p)!;
            jumpEarLift = -0.35 * p;
          } else if (j < 0.56) {
            final p = (j - 0.16) / 0.40;
            final arc = math.sin(p * math.pi);
            jumpDy = -arc * 20.0;
            jumpSx = 1.0 - arc * 0.10;
            jumpSy = 1.0 + arc * 0.14;
            jumpRot = math.sin(p * math.pi * 2.0) * 0.08;
            jumpEarLift = arc * 0.95;
            pokeSparkle = arc;
          } else {
            final p = (j - 0.56) / 0.44;
            final bounce = math.sin(p * math.pi) * (1.0 - p);
            jumpDy = bounce * 7.0;
            jumpSx = 1.0 + bounce * 0.12;
            jumpSy = 1.0 - bounce * 0.12;
            jumpEarLift = -bounce * 0.4;
            pokeSparkle = (1.0 - p) * 0.7;
          }
        }

        // Press squish combined with jump stretch
        final scaleX = jumpSx * (1.0 + sq * 0.14);
        final scaleY = jumpSy * (1.0 - sq * 0.14);
        final pressDy = sq * 5.0;
        final lookTilt = _currentLook.dx * 0.06;

        // Blink closure: 0 = wide open, 1 = happily squeezed shut
        final autoBlink = blinkCtrl.value > 0 && blinkCtrl.value < 1
            ? math.sin(blinkCtrl.value * math.pi)
            : 0.0;
        final blinkAmount = math.max(autoBlink, widget.externalBlink).clamp(0.0, 1.0);

    // Starry eyes when celebrating or briefly after tap/poke
    final effectiveMood = widget.isShy ? RupiMood.shy : widget.mood;
    final showStarry = !widget.isShy &&
        effectiveMood != RupiMood.chilly &&
        effectiveMood != RupiMood.sleepy &&
        effectiveMood != RupiMood.proud &&
        effectiveMood != RupiMood.wink &&
        (widget.isStarry ||
            effectiveMood == RupiMood.celebrating ||
            _tempStarry);
    final starSpin = (widget.externalPhase * math.pi * 0.5) + (j * math.pi);

    // Subtle mood-based ear lift (perky when proud/celebrating, droopy when sleepy/cautious)
    final moodEarBias = switch (effectiveMood) {
      RupiMood.celebrating || RupiMood.proud || RupiMood.wink => 0.22,
      RupiMood.sleepy => -0.38,
      RupiMood.cautious => -0.22,
      RupiMood.chilly => -0.15,
      _ => 0.0,
    };

    // Ear flutter combines jump lift, press tuck, blink wiggle & external phase
    final idleEar = math.sin(widget.externalPhase * math.pi * 2.0) * 0.28;
    final totalEarLift =
        (jumpEarLift -
                sq * 0.25 +
                autoBlink * 0.2 +
                idleEar +
                moodEarBias +
                widget.externalEarLift)
            .clamp(-1.0, 1.2);

    return Transform.translate(
      offset: Offset(0, jumpDy + pressDy),
      child: Transform.rotate(
        angle: jumpRot + lookTilt,
        child: Transform(
          alignment: Alignment.bottomCenter,
          transform: Matrix4.diagonal3Values(scaleX, scaleY, 1.0),
          child: CustomPaint(
            size: Size(widget.width, widget.height),
            painter: _RupiVectorRigPainter(
              look: _currentLook,
              blinkAmount: blinkAmount,
              earLift: totalEarLift,
              isStarry: showStarry,
              isShy: effectiveMood == RupiMood.shy,
              mood: effectiveMood,
              starSpin: starSpin,
              pokeSparkle: pokeSparkle,
            ),
          ),
        ),
      ),
    );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    _ensureInitialized();

    final mascotVisual = SizedBox(
      width: widget.width,
      height: widget.height,
      child: _useRive && _fileLoader != null
          ? _buildRiveCanvas()
          : _buildInteractiveVectorRig(),
    );

    if (!widget.interactive) {
      return mascotVisual;
    }

    return Semantics(
      label: 'Maskot Rupi interaktif',
      hint: 'Ketuk atau usap Rupi',
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTapDown: _handlePointerDown,
        onTap: _handleTap,
        onTapCancel: _handleTapCancel,
        onPanUpdate: _handlePanUpdate,
        onPanEnd: _handlePanEnd,
        child: mascotVisual,
      ),
    );
  }
}

/// Renders Rupi's exact 176×154 Figma vector geometry (`5:6` / `5:24`) with
/// independently articulated banknote ears, live eye-tracking pupils, spinning
/// 4-point star sparkles, natural cheek-lift blinking, and shy privacy mode.
class _RupiVectorRigPainter extends CustomPainter {
  const _RupiVectorRigPainter({
    required this.look,
    required this.blinkAmount,
    required this.earLift,
    required this.isStarry,
    required this.isShy,
    required this.mood,
    required this.starSpin,
    required this.pokeSparkle,
  });

  final Offset look;
  final double blinkAmount;
  final double earLift;
  final bool isStarry;
  final bool isShy;
  final RupiMood mood;
  final double starSpin;
  final double pokeSparkle;

  static const Color _banknoteBlue = Color(0xFF41CAFA);
  static const Color _banknoteDot = Color(0xFFAAE8FF);
  static const Color _walletGold = Color(0xFFFFC546);
  static const Color _cream = Color(0xFFFBF2E2);
  static const Color _plumInk = Color(0xFF29222E);
  static const Color _blushPeach = Color(0xFFFF9A7B);
  static const Color _frostIce = Color(0xFF7DD3FC);
  static const Color _sleepLavender = Color(0xFFA78BFA);

  @override
  void paint(Canvas canvas, Size size) {
    // Aspect-preserving scale from Figma 176 x 154 artboard
    final sx = size.width / 176.0;
    final sy = size.height / 154.0;
    final scale = math.min(sx, sy);
    final offsetX = (size.width - 176.0 * scale) * 0.5;
    final offsetY = (size.height - 154.0 * scale) * 0.5;

    canvas.save();
    canvas.translate(offsetX, offsetY);
    canvas.scale(scale, scale);

    // 1. Articulated Left Banknote Ear (pivots around base x=61, y=52)
    final earAngle = earLift * 0.14;
    final earParallaxX = -look.dx * 2.8;
    final earLiftY = -earLift * 3.8;

    canvas.save();
    canvas.translate(61.0 + earParallaxX, 52.0 + earLiftY);
    canvas.rotate(-earAngle);
    canvas.translate(-61.0, -52.0);
    _drawLeftBanknote(canvas);
    canvas.restore();

    // 2. Articulated Right Banknote Ear (pivots around base x=114, y=52)
    canvas.save();
    canvas.translate(114.0 + earParallaxX, 52.0 + earLiftY);
    canvas.rotate(earAngle);
    canvas.translate(-114.0, -52.0);
    _drawRightBanknote(canvas);
    canvas.restore();

    // 3. Plump Golden Wallet Body + Flap Seam + Clasp Buckle
    _drawWalletBody(canvas);

    // 4. Face Group (shifts slightly with gaze for subtle 2.5D head turn!)
    final faceShiftX = look.dx * 3.2;
    final faceShiftY = look.dy * 2.4;
    canvas.save();
    canvas.translate(faceShiftX, faceShiftY);

    if (mood == RupiMood.proud) {
      _drawCoolShades(canvas);
    } else {
      _drawEye(canvas, center: const Offset(56.61, 112.48), isLeft: true);
      _drawEye(canvas, center: const Offset(119.54, 112.48), isLeft: false);
    }
    _drawSmile(canvas);
    _drawMoodAccents(canvas);

    canvas.restore();

    // 5. Mini poke sparkle burst around Rupi's ears when tapped!
    if (pokeSparkle > 0.02) {
      _drawPokeSparkles(canvas, pokeSparkle);
    }

    canvas.restore();
  }

  void _drawLeftBanknote(Canvas canvas) {
    final path = Path()
      ..moveTo(40.25, 53.76)
      ..cubicTo(33.04, 27.13, 30.28, 13.62, 31.99, 13.22)
      ..cubicTo(33.79, 13.01, 44.45, 8.76, 63.97, 0.45)
      ..cubicTo(65.87, -0.15, 66.88, 0.70, 66.98, 3.00)
      ..cubicTo(70.58, 29.63, 75.99, 46.05, 83.19, 52.26)
      ..close();
    canvas.drawPath(path, Paint()..color = _banknoteBlue);
    canvas.drawCircle(
      const Offset(55.41, 31.84),
      11.86,
      Paint()..color = _banknoteDot,
    );
  }

  void _drawRightBanknote(Canvas canvas) {
    final path = Path()
      ..moveTo(135.45, 53.76)
      ..cubicTo(142.66, 27.13, 145.42, 13.62, 143.71, 13.22)
      ..cubicTo(141.91, 13.01, 131.25, 8.76, 111.73, 0.45)
      ..cubicTo(109.83, -0.15, 108.82, 0.70, 108.72, 3.00)
      ..cubicTo(105.12, 29.63, 99.71, 46.05, 92.51, 52.26)
      ..close();
    canvas.drawPath(path, Paint()..color = _banknoteBlue);
    canvas.drawCircle(
      const Offset(120.29, 31.69),
      11.86,
      Paint()..color = _banknoteDot,
    );
  }

  void _drawWalletBody(Canvas canvas) {
    final body = Path()
      ..moveTo(35.59, 49.71)
      ..cubicTo(70.53, 51.01, 105.47, 50.91, 140.41, 49.41)
      ..cubicTo(156.43, 49.31, 166.59, 56.26, 170.89, 70.28)
      ..cubicTo(176.90, 93.86, 178.25, 127.95, 171.19, 134.85)
      ..cubicTo(150.77, 157.53, 25.23, 160.23, 4.81, 134.70)
      ..cubicTo(-2.70, 125.54, -0.45, 91.15, 5.41, 69.83)
      ..cubicTo(9.91, 56.91, 19.97, 50.21, 35.59, 49.71)
      ..close();
    canvas.drawPath(body, Paint()..color = _walletGold);

    // Cream flap seam
    final seam = Path()
      ..moveTo(6.16, 66.08)
      ..lineTo(88.0, 92.66)
      ..lineTo(169.24, 65.92);
    canvas.drawPath(
      seam,
      Paint()
        ..color = _cream
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.9
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // Cream clasp buckle
    final clasp = Path()
      ..moveTo(82.59, 81.99)
      ..cubicTo(86.20, 81.59, 89.80, 81.59, 93.41, 81.99)
      ..lineTo(95.66, 97.91)
      ..cubicTo(90.55, 98.71, 85.50, 98.71, 80.49, 97.91)
      ..close();
    canvas.drawPath(clasp, Paint()..color = _cream);
  }

  void _drawEye(Canvas canvas, {required Offset center, required bool isLeft}) {
    // 1. Shy peek-a-boo OR winking right eye (^_^ / ^)
    if (isShy || (mood == RupiMood.wink && !isLeft)) {
      final blushRect = Rect.fromCenter(
        center: Offset(center.dx, center.dy + 13),
        width: 24,
        height: 11,
      );
      canvas.drawOval(
        blushRect,
        Paint()..color = _blushPeach.withValues(alpha: 0.48),
      );
      final arc = Path()
        ..moveTo(center.dx - 13, center.dy + 3)
        ..quadraticBezierTo(
          center.dx,
          center.dy - 10,
          center.dx + 13,
          center.dy + 3,
        );
      canvas.drawPath(
        arc,
        Paint()
          ..color = _plumInk
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          ..strokeCap = StrokeCap.round,
      );
      return;
    }

    // 2. Chilly frozen shivering eyes (> <)
    if (mood == RupiMood.chilly) {
      final chevron = Path();
      if (isLeft) {
        chevron
          ..moveTo(center.dx - 11, center.dy - 9)
          ..lineTo(center.dx + 8, center.dy)
          ..lineTo(center.dx - 11, center.dy + 9);
      } else {
        chevron
          ..moveTo(center.dx + 11, center.dy - 9)
          ..lineTo(center.dx - 8, center.dy)
          ..lineTo(center.dx + 11, center.dy + 9);
      }
      canvas.drawPath(
        chevron,
        Paint()
          ..color = _plumInk
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.8
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      // Icy rosy frost cheeks
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(center.dx, center.dy + 14),
          width: 22,
          height: 9,
        ),
        Paint()..color = _frostIce.withValues(alpha: 0.55),
      );
      return;
    }

    // 3. Sleepy relaxed closed eyelids (u u)
    if (mood == RupiMood.sleepy) {
      final lid = Path()
        ..moveTo(center.dx - 13, center.dy - 1)
        ..quadraticBezierTo(
          center.dx,
          center.dy + 10,
          center.dx + 13,
          center.dy - 1,
        );
      canvas.drawPath(
        lid,
        Paint()
          ..color = _plumInk
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.4
          ..strokeCap = StrokeCap.round,
      );
      return;
    }

    // Smooth vertical squash when blinking
    final openScaleY = (1.0 - blinkAmount * 0.86).clamp(0.12, 1.0);
    final pupilDx = look.dx * 4.4;
    final pupilDy = look.dy * 3.8;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(1.0, openScaleY);

    // Cream sclera
    canvas.drawCircle(Offset.zero, 17.12, Paint()..color = _cream);

    // Dark iris tracking pointer (slightly smaller when cautious for wide-eyed look)
    final irisRadius = mood == RupiMood.cautious ? 10.6 : 12.61;
    final irisCenter = Offset(pupilDx, 0.45 + pupilDy);
    canvas.drawCircle(irisCenter, irisRadius, Paint()..color = _plumInk);

    // Starry-eyed 4-point sparkle pupil OR playful catchlight
    if (isStarry || (mood == RupiMood.wink && isLeft)) {
      canvas.save();
      canvas.translate(irisCenter.dx, irisCenter.dy);
      canvas.rotate(isLeft ? starSpin : -starSpin);
      final star = _fourPointStarPath(mood == RupiMood.wink ? 9.4 : 11.4);
      canvas.drawPath(star, Paint()..color = _cream);
      canvas.restore();
    } else {
      canvas.drawCircle(
        irisCenter + const Offset(-3.8, -3.8),
        mood == RupiMood.cautious ? 2.8 : 3.2,
        Paint()..color = _cream.withValues(alpha: 0.92),
      );
      if (mood == RupiMood.happy) {
        canvas.drawCircle(
          irisCenter + const Offset(3.4, 3.6),
          1.5,
          Paint()..color = _cream.withValues(alpha: 0.65),
        );
      }
    }

    canvas.restore();

    // Smiling golden lower cheek crescent (rises slightly during happy blinks!)
    final cheekLift = blinkAmount * 4.2 + (isStarry ? 1.4 : 0.0);
    final cheekRect = Rect.fromCenter(
      center: Offset(center.dx, 135.75 - cheekLift),
      width: 36.94,
      height: 30.33,
    );
    canvas.drawOval(cheekRect, Paint()..color = _walletGold);

    // Subtle rosy blush on celebrating & wink left eye
    if (mood == RupiMood.celebrating || mood == RupiMood.wink) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(center.dx, center.dy + 16),
          width: 22,
          height: 9,
        ),
        Paint()..color = _blushPeach.withValues(alpha: 0.45),
      );
    }

    // Worried angled eyebrows for cautious mood
    if (mood == RupiMood.cautious) {
      final brow = Path();
      if (isLeft) {
        brow
          ..moveTo(center.dx - 14, center.dy - 17)
          ..lineTo(center.dx + 10, center.dy - 22);
      } else {
        brow
          ..moveTo(center.dx - 10, center.dy - 22)
          ..lineTo(center.dx + 14, center.dy - 17);
      }
      canvas.drawPath(
        brow,
        Paint()
          ..color = _plumInk
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.0
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  void _drawCoolShades(Canvas canvas) {
    final lensPaint = Paint()..color = _plumInk;
    final leftLens = RRect.fromRectAndCorners(
      const Rect.fromLTWH(34, 98, 45, 29),
      topLeft: const Radius.circular(8),
      topRight: const Radius.circular(8),
      bottomLeft: const Radius.circular(18),
      bottomRight: const Radius.circular(18),
    );
    final rightLens = RRect.fromRectAndCorners(
      const Rect.fromLTWH(97, 98, 45, 29),
      topLeft: const Radius.circular(8),
      topRight: const Radius.circular(8),
      bottomLeft: const Radius.circular(18),
      bottomRight: const Radius.circular(18),
    );
    canvas.drawRRect(leftLens, lensPaint);
    canvas.drawRRect(rightLens, lensPaint);

    // Bridge & temples
    final framePaint = Paint()
      ..color = _plumInk
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(77, 106), const Offset(99, 106), framePaint);
    canvas.drawLine(const Offset(24, 104), const Offset(36, 104), framePaint);
    canvas.drawLine(const Offset(140, 104), const Offset(152, 104), framePaint);

    // Glossy diagonal lens reflections
    final glintPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.42)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(44, 118), const Offset(55, 105), glintPaint);
    canvas.drawLine(const Offset(54, 118), const Offset(62, 109), glintPaint);
    canvas.drawLine(const Offset(107, 118), const Offset(118, 105), glintPaint);
    canvas.drawLine(const Offset(117, 118), const Offset(125, 109), glintPaint);
  }

  void _drawSmile(Canvas canvas) {
    final strokePaint = Paint()
      ..color = _plumInk
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    if (mood == RupiMood.chilly) {
      // Shivering wavy mouth (~~~)
      final shiver = Path()
        ..moveTo(76, 127)
        ..quadraticBezierTo(80, 123, 84, 127)
        ..quadraticBezierTo(88, 131, 92, 127)
        ..quadraticBezierTo(96, 123, 100, 127);
      canvas.drawPath(shiver, strokePaint);
      return;
    }

    if (mood == RupiMood.sleepy) {
      // Peaceful tiny "o" yawn mouth
      canvas.drawOval(
        Rect.fromCenter(center: const Offset(88, 127), width: 10, height: 12),
        Paint()..color = _plumInk,
      );
      return;
    }

    if (mood == RupiMood.cautious) {
      // Slightly tense small flat-down curve
      final worried = Path()
        ..moveTo(80, 129)
        ..quadraticBezierTo(88, 125.5, 96, 129);
      canvas.drawPath(worried, strokePaint);
      return;
    }

    if (mood == RupiMood.proud) {
      // Cool confident asymmetric smirk
      final smirk = Path()
        ..moveTo(80, 128)
        ..quadraticBezierTo(91, 132, 101, 123.5);
      canvas.drawPath(smirk, strokePaint..strokeWidth = 3.0);
      return;
    }

    if (mood == RupiMood.celebrating || mood == RupiMood.wink) {
      // Joyful open D-grin!
      final openMouth = Path()
        ..moveTo(77, 124)
        ..lineTo(99, 124)
        ..quadraticBezierTo(98, 137, 88, 137)
        ..quadraticBezierTo(78, 137, 77, 124)
        ..close();
      canvas.drawPath(openMouth, Paint()..color = _plumInk);
      // Warm coral tongue peek
      canvas.drawOval(
        Rect.fromCenter(center: const Offset(88, 133.5), width: 11, height: 5.5),
        Paint()..color = _blushPeach,
      );
      return;
    }

    final curveDepth = isStarry
        ? 132.5
        : isShy
            ? 128.5
            : 130.0;
    final smile = Path()
      ..moveTo(79.59, 125.09)
      ..quadraticBezierTo(88.15, curveDepth, 96.71, 125.09);
    canvas.drawPath(smile, strokePaint);
  }

  void _drawMoodAccents(Canvas canvas) {
    if (mood == RupiMood.chilly) {
      // Crisp floating frost snowflake above right cheek/ear
      final flakePaint = Paint()
        ..color = _frostIce
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round;
      const c = Offset(154, 48);
      for (var i = 0; i < 3; i++) {
        final angle = i * math.pi / 3;
        final dx = math.cos(angle) * 9.5;
        final dy = math.sin(angle) * 9.5;
        canvas.drawLine(
          Offset(c.dx - dx, c.dy - dy),
          Offset(c.dx + dx, c.dy + dy),
          flakePaint,
        );
      }
      return;
    }

    if (mood == RupiMood.sleepy) {
      // Cute floating vector "zZ" bubbles
      final zPaint = Paint()
        ..color = _sleepLavender
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      final bigZ = Path()
        ..moveTo(144, 34)
        ..lineTo(157, 34)
        ..lineTo(144, 48)
        ..lineTo(157, 48);
      final smallZ = Path()
        ..moveTo(131, 52)
        ..lineTo(139, 52)
        ..lineTo(131, 61)
        ..lineTo(139, 61);
      canvas.drawPath(bigZ, zPaint);
      canvas.drawPath(smallZ, zPaint..strokeWidth = 2.3);
      return;
    }

    if (mood == RupiMood.cautious) {
      // Cute sky-blue sweat drop near right side of forehead
      final drop = Path()
        ..moveTo(151, 68)
        ..quadraticBezierTo(158, 79, 151, 84)
        ..quadraticBezierTo(144, 79, 151, 68)
        ..close();
      canvas.drawPath(drop, Paint()..color = _banknoteBlue);
      canvas.drawCircle(
        const Offset(149, 78.5),
        1.6,
        Paint()..color = Colors.white.withValues(alpha: 0.85),
      );
      return;
    }

    if (mood == RupiMood.proud) {
      // Crisp 4-point star glint on the corner of Rupi's shades
      canvas.save();
      canvas.translate(142, 95);
      canvas.rotate(starSpin * 0.6);
      canvas.drawPath(
        _fourPointStarPath(8.5),
        Paint()..color = SakuColors.lime,
      );
      canvas.restore();
    }
  }

  void _drawPokeSparkles(Canvas canvas, double intensity) {
    final specs = <(Offset, double, Color)>[
      (Offset(14 - intensity * 8, 34 - intensity * 12), 7.5, SakuColors.lime),
      (Offset(162 + intensity * 8, 30 - intensity * 14), 8.5, Colors.white),
      (Offset(88, -6 - intensity * 14), 6.5, const Color(0xFFFFE14D)),
      (Offset(20 - intensity * 6, 76), 5.5, const Color(0xFF41CAFA)),
    ];
    for (final (pos, r, color) in specs) {
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(intensity * 0.9);
      canvas.drawPath(
        _fourPointStarPath(r * intensity),
        Paint()..color = color.withValues(alpha: intensity.clamp(0.0, 1.0)),
      );
      canvas.restore();
    }
  }

  Path _fourPointStarPath(double r) {
    return Path()
      ..moveTo(0, -r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..quadraticBezierTo(0, 0, 0, r)
      ..quadraticBezierTo(0, 0, -r, 0)
      ..quadraticBezierTo(0, 0, 0, -r)
      ..close();
  }

  @override
  bool shouldRepaint(covariant _RupiVectorRigPainter oldDelegate) {
    return oldDelegate.look != look ||
        oldDelegate.blinkAmount != blinkAmount ||
        oldDelegate.earLift != earLift ||
        oldDelegate.isStarry != isStarry ||
        oldDelegate.isShy != isShy ||
        oldDelegate.mood != mood ||
        oldDelegate.starSpin != starSpin ||
        oldDelegate.pokeSparkle != pokeSparkle;
  }
}
