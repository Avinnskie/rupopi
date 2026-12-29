import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sakuflow/src/lib/app_theme.dart';

/// Tactile Google Play-style slide-to-confirm pill button.
///
/// Users drag the sliding handle smoothly from left to right across the dark
/// ink track while an Electric Lime fill sweeps behind it. Crossing the
/// confirmation threshold triggers a crisp haptic detent and fires
/// [onConfirmed]. Tapping without dragging plays a subtle rightward nudge to
/// invite the slide gesture.
class SlideToConfirmButton extends StatefulWidget {
  const SlideToConfirmButton({
    super.key,
    required this.label,
    required this.onConfirmed,
    this.isLoading = false,
    this.enabled = true,
    this.height = 54,
    this.trackColor = SakuColors.inkFill,
    this.fillColor = SakuColors.lime,
    this.labelColor = Colors.white,
    this.chevronColor = SakuColors.onRupi,
  });

  final String label;
  final FutureOr<void> Function() onConfirmed;
  final bool isLoading;
  final bool enabled;
  final double height;
  final Color trackColor;
  final Color fillColor;
  final Color labelColor;
  final Color chevronColor;

  @override
  State<SlideToConfirmButton> createState() => _SlideToConfirmButtonState();
}

class _SlideToConfirmButtonState extends State<SlideToConfirmButton>
    with TickerProviderStateMixin {
  static const double _trackInset = 4.0;
  static const double _thumbWidth = 54.0;
  static const double _confirmThreshold = 0.84;

  late final AnimationController _shimmerCtrl;
  late final AnimationController _snapCtrl;
  late final AnimationController _nudgeCtrl;

  double _progress = 0.0;
  double _snapStart = 0.0;
  double _snapEnd = 0.0;
  bool _isDragging = false;
  bool _passedThreshold = false;
  bool _confirming = false;

  bool get _isBusy => widget.isLoading || _confirming;

  @override
  void initState() {
    super.initState();
    _shimmerCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
    _snapCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    )..addListener(() {
        final t = Curves.easeOutCubic.transform(_snapCtrl.value);
        setState(() {
          _progress = _snapStart + (_snapEnd - _snapStart) * t;
        });
      });
    _nudgeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
  }

  @override
  void dispose() {
    _shimmerCtrl.dispose();
    _snapCtrl.dispose();
    _nudgeCtrl.dispose();
    super.dispose();
  }

  void _animateProgressTo(double target, {int durationMs = 240}) {
    _snapCtrl.stop();
    _snapStart = _progress;
    _snapEnd = target.clamp(0.0, 1.0);
    _snapCtrl.duration = Duration(milliseconds: durationMs);
    _snapCtrl.forward(from: 0);
  }

  void _handleTapNudge() {
    if (_isBusy || !widget.enabled || _isDragging) return;
    HapticFeedback.lightImpact();
    _nudgeCtrl.forward(from: 0);
  }

  void _handleDragStart(DragStartDetails details) {
    if (_isBusy || !widget.enabled) return;
    _snapCtrl.stop();
    _nudgeCtrl.stop();
    _nudgeCtrl.value = 0;
    HapticFeedback.selectionClick();
    setState(() {
      _isDragging = true;
      _passedThreshold = _progress >= _confirmThreshold;
    });
  }

  void _handleDragUpdate(DragUpdateDetails details, double maxTravel) {
    if (!_isDragging || _isBusy || !widget.enabled || maxTravel <= 0) return;
    final next = (_progress + (details.delta.dx / maxTravel)).clamp(0.0, 1.0);
    final nowPassed = next >= _confirmThreshold;
    if (nowPassed && !_passedThreshold) {
      HapticFeedback.mediumImpact();
    }
    setState(() {
      _progress = next;
      _passedThreshold = nowPassed;
    });
  }

  Future<void> _handleDragEnd(DragEndDetails details) async {
    if (!_isDragging) return;
    final velocityX = details.primaryVelocity ?? 0.0;
    final shouldConfirm =
        _progress >= _confirmThreshold ||
        (velocityX > 650 && _progress >= 0.42);

    setState(() {
      _isDragging = false;
      _passedThreshold = false;
    });

    if (shouldConfirm) {
      await _triggerConfirm();
    } else {
      _animateProgressTo(0.0, durationMs: 250);
    }
  }

  void _handleDragCancel() {
    if (!_isDragging) return;
    setState(() {
      _isDragging = false;
      _passedThreshold = false;
    });
    _animateProgressTo(0.0, durationMs: 240);
  }

  Future<void> _triggerConfirm() async {
    if (_isBusy || !widget.enabled) return;
    HapticFeedback.mediumImpact();
    _animateProgressTo(1.0, durationMs: 140);
    setState(() => _confirming = true);
    try {
      await widget.onConfirmed();
    } finally {
      if (mounted) {
        setState(() => _confirming = false);
        _animateProgressTo(0.0, durationMs: 260);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final disabled = !widget.enabled && !_isBusy;
    final thumbHeight = widget.height - (_trackInset * 2);

    return Semantics(
      button: true,
      enabled: !disabled && !_isBusy,
      label: widget.label,
      hint: 'Geser ke kanan untuk konfirmasi',
      onTap: (!disabled && !_isBusy) ? () => _triggerConfirm() : null,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final trackWidth = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : 320.0;
          final maxTravel = math.max(
            1.0,
            trackWidth - _thumbWidth - (_trackInset * 2),
          );

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _handleTapNudge,
            onHorizontalDragStart: _handleDragStart,
            onHorizontalDragUpdate: (d) => _handleDragUpdate(d, maxTravel),
            onHorizontalDragEnd: _handleDragEnd,
            onHorizontalDragCancel: _handleDragCancel,
            child: AnimatedBuilder(
              animation: Listenable.merge([_shimmerCtrl, _nudgeCtrl]),
              builder: (context, _) {
                final nudgeFraction = _nudgeCtrl.isAnimating
                    ? math.sin(_nudgeCtrl.value * math.pi) * 0.14
                    : 0.0;
                final effectiveProgress = _isBusy
                    ? 1.0
                    : (_progress + nudgeFraction).clamp(0.0, 1.0);
                final thumbLeft = _trackInset + (maxTravel * effectiveProgress);
                final fillWidth =
                    _thumbWidth + (maxTravel * effectiveProgress);
                final labelOpacity = _isBusy
                    ? 0.0
                    : (1.0 - (effectiveProgress * 1.9)).clamp(0.0, 1.0);
                final shimmerPos = (_shimmerCtrl.value * 2.4) - 0.7;

                return Container(
                  width: double.infinity,
                  height: widget.height,
                  decoration: BoxDecoration(
                    color: disabled
                        ? widget.trackColor.withValues(alpha: 0.45)
                        : widget.trackColor,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // Subtle shimmering label (no inline icon)
                        if (labelOpacity > 0.01)
                          Positioned.fill(
                            child: Padding(
                              padding: const EdgeInsets.only(
                                left: _thumbWidth + _trackInset + 6,
                                right: 20,
                              ),
                              child: Opacity(
                                opacity: labelOpacity,
                                child: Center(
                                  child: ShaderMask(
                                    blendMode: BlendMode.srcIn,
                                    shaderCallback: (bounds) {
                                      if (_isDragging || disabled) {
                                        return LinearGradient(
                                          colors: [
                                            widget.labelColor,
                                            widget.labelColor,
                                          ],
                                        ).createShader(bounds);
                                      }
                                      return LinearGradient(
                                        begin: Alignment.centerLeft,
                                        end: Alignment.centerRight,
                                        colors: [
                                          widget.labelColor.withValues(
                                            alpha: 0.76,
                                          ),
                                          widget.labelColor,
                                          widget.fillColor,
                                          widget.labelColor,
                                          widget.labelColor.withValues(
                                            alpha: 0.76,
                                          ),
                                        ],
                                        stops: [
                                          (shimmerPos - 0.35).clamp(0.0, 1.0),
                                          (shimmerPos - 0.12).clamp(0.0, 1.0),
                                          shimmerPos.clamp(0.0, 1.0),
                                          (shimmerPos + 0.12).clamp(0.0, 1.0),
                                          (shimmerPos + 0.35).clamp(0.0, 1.0),
                                        ],
                                      ).createShader(bounds);
                                    },
                                    child: Text(
                                      widget.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: widget.labelColor,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: -0.2,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),

                        // Expanding Google Play-style Electric Lime sweep fill
                        Positioned(
                          left: _trackInset,
                          top: _trackInset,
                          bottom: _trackInset,
                          width: fillWidth,
                          child: Container(
                            decoration: BoxDecoration(
                              color: disabled
                                  ? widget.fillColor.withValues(alpha: 0.5)
                                  : widget.fillColor,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),

                        // Leading sliding thumb / handle
                        if (!_isBusy)
                          Positioned(
                            left: thumbLeft,
                            top: _trackInset,
                            width: _thumbWidth,
                            height: thumbHeight,
                            child: Transform.scale(
                              scale: _passedThreshold ? 1.04 : 1.0,
                              child: Container(
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: disabled
                                      ? widget.fillColor.withValues(alpha: 0.5)
                                      : widget.fillColor,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: CustomPaint(
                                  size: const Size(18, 14),
                                  painter: _SlideChevronPainter(
                                    color: widget.chevronColor,
                                    phase: _isDragging
                                        ? 0.5
                                        : _shimmerCtrl.value,
                                    active: _passedThreshold,
                                  ),
                                ),
                              ),
                            ),
                          ),

                        // Minimalist centered spinner during saving
                        if (_isBusy)
                          SizedBox(
                            width: 19,
                            height: 19,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: widget.chevronColor,
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

/// Draws a razor-clean pair of directional chevrons inside the sliding handle,
/// subtly breathing forward to cue the slide gesture without bulky icons.
class _SlideChevronPainter extends CustomPainter {
  const _SlideChevronPainter({
    required this.color,
    required this.phase,
    required this.active,
  });

  final Color color;
  final double phase;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2;
    const h = 4.6;
    const w = 4.4;
    final drift = math.sin(phase * math.pi * 2) * 1.1;

    final firstAlpha = active ? 0.55 : (0.38 + 0.35 * (0.5 + 0.5 * math.sin(phase * math.pi * 2)));
    final secondAlpha = active ? 1.0 : (0.68 + 0.32 * (0.5 + 0.5 * math.sin((phase * math.pi * 2) - 0.9)));

    void drawChevron(double x, double alpha) {
      final paint = Paint()
        ..color = color.withValues(alpha: alpha.clamp(0.0, 1.0))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      final path = Path()
        ..moveTo(x - w / 2, cy - h)
        ..lineTo(x + w / 2, cy)
        ..lineTo(x - w / 2, cy + h);
      canvas.drawPath(path, paint);
    }

    drawChevron(size.width * 0.34 + drift, firstAlpha);
    drawChevron(size.width * 0.68 + drift, secondAlpha);
  }

  @override
  bool shouldRepaint(covariant _SlideChevronPainter oldDelegate) {
    return oldDelegate.phase != phase ||
        oldDelegate.active != active ||
        oldDelegate.color != color;
  }
}
