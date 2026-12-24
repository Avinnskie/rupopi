import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';

/// Translucent receipt-framing overlay with Rupopi corner brackets and an
/// on-demand scanning beam animation (only animates while [isScanning] is true).
class CameraViewfinderOverlay extends StatefulWidget {
  const CameraViewfinderOverlay({
    super.key,
    this.isScanning = false,
    this.showGuidePill = true,
    this.guideText = 'Arahkan struk di dalam bingkai',
  });

  final bool isScanning;
  final bool showGuidePill;
  final String guideText;

  @override
  State<CameraViewfinderOverlay> createState() =>
      _CameraViewfinderOverlayState();
}

class _CameraViewfinderOverlayState extends State<CameraViewfinderOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _beamController;

  @override
  void initState() {
    super.initState();
    _beamController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    if (widget.isScanning) {
      _beamController.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant CameraViewfinderOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isScanning && !_beamController.isAnimating) {
      _beamController.repeat(reverse: true);
    } else if (!widget.isScanning && _beamController.isAnimating) {
      _beamController.stop();
      _beamController.reset();
    }
  }

  @override
  void dispose() {
    _beamController.dispose();
    super.dispose();
  }

  Rect _computeCutoutRect(Size size) {
    final frameWidth = (size.width * 0.72).clamp(200.0, 320.0);
    final availableHeight = (size.height - 236).clamp(240.0, 540.0);
    final frameHeight = (size.height * 0.60).clamp(260.0, availableHeight);
    final top = ((size.height - frameHeight) * 0.45).clamp(84.0, 176.0);
    final left = (size.width - frameWidth) / 2;
    return Rect.fromLTWH(left, top, frameWidth, frameHeight);
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, constraints.maxHeight);
          final cutout = _computeCutoutRect(size);

          return Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(
                size: size,
                painter: _ViewfinderMaskPainter(cutout: cutout),
              ),
              if (widget.isScanning)
                Positioned.fromRect(
                  rect: cutout.deflate(6),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: AnimatedBuilder(
                      animation: _beamController,
                      builder: (_, _) {
                        return Align(
                          alignment: Alignment(
                            0,
                            -1 + (_beamController.value * 2),
                          ),
                          child: Container(
                            height: 3,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  SakuColors.lime.withValues(alpha: 0.0),
                                  SakuColors.lime,
                                  SakuColors.lime.withValues(alpha: 0.0),
                                ],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: SakuColors.lime.withValues(alpha: 0.65),
                                  blurRadius: 12,
                                  spreadRadius: 2,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              if (widget.showGuidePill && !widget.isScanning)
                Positioned(
                  left: 28,
                  right: 28,
                  top: cutout.bottom + 16,
                  child: Text(
                    widget.guideText,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.84),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      letterSpacing: -0.1,
                      shadows: const [
                        Shadow(
                          color: Color(0x99000000),
                          blurRadius: 8,
                          offset: Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _ViewfinderMaskPainter extends CustomPainter {
  const _ViewfinderMaskPainter({required this.cutout});

  final Rect cutout;

  @override
  void paint(Canvas canvas, Size size) {
    // Open, unobstructed viewfinder with ONLY 4 crisp thin L-shaped corner
    // brackets (matching the minimalist bill-scanner reference).
    const cornerRadius = 5.5;
    const arm = 22.0;
    const r = cornerRadius;
    final l = cutout.left;
    final t = cutout.top;
    final ri = cutout.right;
    final b = cutout.bottom;

    final bracketsPath = Path()
      // Top-left
      ..moveTo(l, t + arm)
      ..lineTo(l, t + r)
      ..quadraticBezierTo(l, t, l + r, t)
      ..lineTo(l + arm, t)
      // Top-right
      ..moveTo(ri - arm, t)
      ..lineTo(ri - r, t)
      ..quadraticBezierTo(ri, t, ri, t + r)
      ..lineTo(ri, t + arm)
      // Bottom-left
      ..moveTo(l, b - arm)
      ..lineTo(l, b - r)
      ..quadraticBezierTo(l, b, l + r, b)
      ..lineTo(l + arm, b)
      // Bottom-right
      ..moveTo(ri - arm, b)
      ..lineTo(ri - r, b)
      ..quadraticBezierTo(ri, b, ri, b - r)
      ..lineTo(ri, b - arm);

    // Subtle soft shadow stroke so thin white brackets stay readable on bright paper/tables
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.24)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5);
    canvas.drawPath(bracketsPath, shadowPaint);

    final bracketPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.94)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(bracketsPath, bracketPaint);
  }

  @override
  bool shouldRepaint(covariant _ViewfinderMaskPainter oldDelegate) {
    return oldDelegate.cutout != cutout;
  }
}
