import 'dart:io';

import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';

import '../atoms/index.dart';

/// Multi-stage receipt analysis animation inspired by clean mobile bill
/// scanners:
/// 1. Framed photo zoom-settle inside crisp thin L-shaped corner brackets.
/// 2. Vertical ping-pong translucent lavender-violet gradient sweep gliding
///    smoothly up & down across the receipt while ML Kit extracts text.
/// 3. Crisp white status pill ("Memindai struk...") centered below the receipt.
/// 4. Right-to-left pure-white curtain wipe seamlessly revealing Tinjau Struk.
class ReceiptScanAnalyzerOverlay extends StatefulWidget {
  const ReceiptScanAnalyzerOverlay({
    super.key,
    this.imagePath,
    this.isCompleting = false,
    this.onWipeComplete,
    this.onCancel,
    this.statusLabel = 'Memindai struk...',
  });

  final String? imagePath;
  final bool isCompleting;
  final VoidCallback? onWipeComplete;
  final VoidCallback? onCancel;
  final String statusLabel;

  @override
  State<ReceiptScanAnalyzerOverlay> createState() =>
      _ReceiptScanAnalyzerOverlayState();
}

class _ReceiptScanAnalyzerOverlayState extends State<ReceiptScanAnalyzerOverlay>
    with TickerProviderStateMixin {
  AnimationController? _entranceCtrl;
  AnimationController? _sweepCtrl;
  AnimationController? _wipeCtrl;
  bool _wipeCallbackFired = false;

  void _ensureControllers() {
    if (_entranceCtrl == null) {
      _entranceCtrl = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 340),
      )..forward();
    }
    if (_sweepCtrl == null) {
      _sweepCtrl = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1250),
      )..repeat(reverse: true);
    }
    if (_wipeCtrl == null) {
      _wipeCtrl = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 420),
      )..addStatusListener(_handleWipeStatus);
    }
  }

  void _handleWipeStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && !_wipeCallbackFired) {
      _wipeCallbackFired = true;
      widget.onWipeComplete?.call();
    }
  }

  @override
  void initState() {
    super.initState();
    _ensureControllers();
    if (widget.isCompleting) {
      _startWipe();
    }
  }

  @override
  void reassemble() {
    super.reassemble();
    _ensureControllers();
  }

  @override
  void didUpdateWidget(covariant ReceiptScanAnalyzerOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    _ensureControllers();
    if (widget.isCompleting && !oldWidget.isCompleting) {
      _startWipe();
    } else if (!widget.isCompleting && oldWidget.isCompleting) {
      _wipeCallbackFired = false;
      _wipeCtrl?.reset();
      if (_sweepCtrl != null && !_sweepCtrl!.isAnimating) {
        _sweepCtrl!.repeat(reverse: true);
      }
    }
  }

  void _startWipe() {
    _wipeCallbackFired = false;
    _wipeCtrl?.forward(from: 0);
  }

  @override
  void dispose() {
    _entranceCtrl?.dispose();
    _sweepCtrl?.dispose();
    _wipeCtrl?.removeStatusListener(_handleWipeStatus);
    _wipeCtrl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _ensureControllers();
    final entranceAnim = CurvedAnimation(
      parent: _entranceCtrl!,
      curve: Curves.easeOutCubic,
    );
    final sweepAnim = CurvedAnimation(
      parent: _sweepCtrl!,
      curve: Curves.easeInOutCubic,
    );
    final wipeAnim = CurvedAnimation(
      parent: _wipeCtrl!,
      curve: Curves.easeInOutCubic,
    );

    final hasValidFile =
        widget.imagePath != null &&
        widget.imagePath!.isNotEmpty &&
        File(widget.imagePath!).existsSync();

    return ColoredBox(
      color: const Color(0xFF14181F),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxW = constraints.maxWidth;
          final maxH = constraints.maxHeight;
          final receiptW = (maxW * 0.72).clamp(200.0, 316.0);
          final receiptH = (maxH * 0.56).clamp(250.0, 468.0);

          return Stack(
            fit: StackFit.expand,
            children: [
              // 1. Subtle darkened photo backdrop (or clean slate gradient)
              if (hasValidFile)
                Positioned.fill(
                  child: ColorFiltered(
                    colorFilter: ColorFilter.mode(
                      Colors.black.withValues(alpha: 0.72),
                      BlendMode.darken,
                    ),
                    child: Image.file(
                      File(widget.imagePath!),
                      fit: BoxFit.cover,
                      cacheWidth: 720,
                    ),
                  ),
                )
              else
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0xFF1A1F28),
                        Color(0xFF12161C),
                        Color(0xFF0C0F14),
                      ],
                    ),
                  ),
                ),

              // 2. Centered framed receipt + thin L-brackets + vertical ping-pong sweep
              SafeArea(
                child: Column(
                  children: [
                    // Minimal top header with optional Cancel button
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
                      child: Row(
                        children: [
                          if (widget.onCancel != null && !widget.isCompleting)
                            Tooltip(
                              message: 'Batalkan pemindaian',
                              child: Semantics(
                                button: true,
                                label: 'Batalkan pemindaian',
                                child: BouncyTap(
                                  onTap: widget.onCancel,
                                  child: Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.10,
                                      ),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: 0.14,
                                        ),
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.close_rounded,
                                      size: 19,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            )
                          else
                            const SizedBox(width: 38, height: 38),
                          const Expanded(
                            child: Text(
                              'AI Scan Struk',
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ),
                          const SizedBox(width: 38, height: 38),
                        ],
                      ),
                    ),

                    const Spacer(),

                    // Zoom-settle framed receipt + L-brackets + translucent gradient sweep
                    AnimatedBuilder(
                      animation: Listenable.merge([entranceAnim, sweepAnim]),
                      builder: (context, child) {
                        final scale = 1.06 - (0.06 * entranceAnim.value);
                        final bracketAlpha =
                            0.74 + (0.26 * (1.0 - (sweepAnim.value - 0.5).abs() * 2));
                        final movingDown =
                            _sweepCtrl!.status != AnimationStatus.reverse;

                        return Opacity(
                          opacity: entranceAnim.value.clamp(0.0, 1.0),
                          child: Transform.scale(
                            scale: scale,
                            child: SizedBox(
                              width: receiptW + 24,
                              height: receiptH + 24,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  // Crisp thin L-shaped corner brackets around receipt
                                  Positioned.fill(
                                    child: CustomPaint(
                                      painter: _CornerBracketsPainter(
                                        color: Colors.white.withValues(
                                          alpha: bracketAlpha.clamp(0.75, 1.0),
                                        ),
                                        strokeWidth: 1.9,
                                        armLength: 22.0,
                                        cornerRadius: 5.5,
                                      ),
                                    ),
                                  ),

                                  // Photographed receipt paper with clipped scan gradient sweep
                                  Container(
                                    width: receiptW,
                                    height: receiptH,
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(10),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(
                                            alpha: 0.36,
                                          ),
                                          blurRadius: 28,
                                          offset: const Offset(0, 12),
                                        ),
                                      ],
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(10),
                                      child: Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          if (hasValidFile)
                                            Image.file(
                                              File(widget.imagePath!),
                                              fit: BoxFit.cover,
                                              cacheWidth: 1080,
                                            )
                                          else
                                            const _FallbackReceiptSkeleton(),

                                          // Vertical ping-pong translucent violet-lavender sweep
                                          CustomPaint(
                                            painter: _ScanSweepBandPainter(
                                              progress: sweepAnim.value,
                                              movingDown: movingDown,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),

                    const Spacer(),

                    // Clean white morphing status pill ("Memindai struk...")
                    Padding(
                      padding: const EdgeInsets.fromLTRB(28, 12, 28, 28),
                      child: AnimatedBuilder(
                        animation: _sweepCtrl!,
                        builder: (context, _) {
                          return Container(
                            constraints: const BoxConstraints(
                              minWidth: 196,
                              maxWidth: 260,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 14,
                            ),
                            decoration: BoxDecoration(
                              color: SakuColors.surface,
                              borderRadius: BorderRadius.circular(999),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.22),
                                  blurRadius: 20,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _PulsingScanDots(phase: _sweepCtrl!.value),
                                const SizedBox(width: 10),
                                Flexible(
                                  child: Text(
                                    widget.statusLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: SakuColors.inkSecondary,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),

              // 3. Crisp right-to-left pure-white curtain wipe transition
              AnimatedBuilder(
                animation: wipeAnim,
                builder: (context, _) {
                  if (wipeAnim.value <= 0.0) {
                    return const SizedBox.shrink();
                  }
                  return Positioned.fill(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FractionallySizedBox(
                        widthFactor: wipeAnim.value.clamp(0.0, 1.0),
                        heightFactor: 1.0,
                        child: const ColoredBox(color: SakuColors.canvas),
                      ),
                    ),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CornerBracketsPainter extends CustomPainter {
  const _CornerBracketsPainter({
    required this.color,
    required this.strokeWidth,
    required this.armLength,
    required this.cornerRadius,
  });

  final Color color;
  final double strokeWidth;
  final double armLength;
  final double cornerRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final w = size.width;
    final h = size.height;
    final a = armLength;
    final r = cornerRadius;

    // Top-left bracket
    final tl = Path()
      ..moveTo(0, a)
      ..lineTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..lineTo(a, 0);

    // Top-right bracket
    final tr = Path()
      ..moveTo(w - a, 0)
      ..lineTo(w - r, 0)
      ..quadraticBezierTo(w, 0, w, r)
      ..lineTo(w, a);

    // Bottom-left bracket
    final bl = Path()
      ..moveTo(0, h - a)
      ..lineTo(0, h - r)
      ..quadraticBezierTo(0, h, r, h)
      ..lineTo(a, h);

    // Bottom-right bracket
    final br = Path()
      ..moveTo(w - a, h)
      ..lineTo(w - r, h)
      ..quadraticBezierTo(w, h, w, h - r)
      ..lineTo(w, h - a);

    canvas.drawPath(tl, paint);
    canvas.drawPath(tr, paint);
    canvas.drawPath(bl, paint);
    canvas.drawPath(br, paint);
  }

  @override
  bool shouldRepaint(covariant _CornerBracketsPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.armLength != armLength;
  }
}

class _ScanSweepBandPainter extends CustomPainter {
  const _ScanSweepBandPainter({
    required this.progress,
    required this.movingDown,
  });

  final double progress;
  final bool movingDown;

  // Signature lavender-violet translucent scan tint faithful to reference
  // while complementing Rupopi's pastel lavender & violet tokens.
  static const Color _scanTint = Color(0xFF41CAFA);
  static const Color _scanEdge = Color(0xFFAAE8FF);

  @override
  void paint(Canvas canvas, Size size) {
    final bandHeight = (size.height * 0.38).clamp(84.0, 175.0);
    final travel = (size.height - bandHeight).clamp(0.0, size.height);
    final top = progress * travel;
    final bandRect = Rect.fromLTWH(0, top, size.width, bandHeight);

    final colors = movingDown
        ? [
            _scanTint.withValues(alpha: 0.06),
            _scanTint.withValues(alpha: 0.24),
            _scanTint.withValues(alpha: 0.36),
          ]
        : [
            _scanTint.withValues(alpha: 0.36),
            _scanTint.withValues(alpha: 0.24),
            _scanTint.withValues(alpha: 0.06),
          ];

    final bandPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: colors,
        stops: const [0.0, 0.55, 1.0],
      ).createShader(bandRect);

    canvas.drawRect(bandRect, bandPaint);

    // Subtle crisp leading hairline on the advancing edge of the band
    final edgeY = movingDown ? bandRect.bottom - 1.2 : bandRect.top + 1.2;
    final edgeRect = Rect.fromLTWH(0, edgeY - 1.1, size.width, 2.2);
    final edgePaint = Paint()
      ..shader = LinearGradient(
        colors: [
          _scanEdge.withValues(alpha: 0.35),
          _scanTint.withValues(alpha: 0.9),
          _scanEdge.withValues(alpha: 0.35),
        ],
      ).createShader(edgeRect);
    canvas.drawRect(edgeRect, edgePaint);
  }

  @override
  bool shouldRepaint(covariant _ScanSweepBandPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.movingDown != movingDown;
  }
}

class _PulsingScanDots extends StatelessWidget {
  const _PulsingScanDots({required this.phase});

  final double phase;

  @override
  Widget build(BuildContext context) {
    const baseColor = Color(0xFF41CAFA);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(3, (index) {
        final shifted = ((phase * 2.0) + (index * 0.28)) % 1.0;
        final intensity = (1.0 - (shifted - 0.5).abs() * 2.0).clamp(0.25, 1.0);
        return Container(
          width: 5.5,
          height: 5.5,
          margin: EdgeInsets.only(right: index == 2 ? 0 : 3.5),
          decoration: BoxDecoration(
            color: baseColor.withValues(alpha: intensity),
            shape: BoxShape.circle,
          ),
        );
      }),
    );
  }
}

/// Clean paper receipt wireframe fallback shown only when no local file path
/// exists (e.g. unit/widget tests or simulated preview). Kertasnya selalu putih,
/// jadi tintanya tidak ikut tema.
class _FallbackReceiptSkeleton extends StatelessWidget {
  const _FallbackReceiptSkeleton();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 84,
              height: 11,
              decoration: BoxDecoration(
                color: SakuColors.onRupi.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Container(
              width: 56,
              height: 6,
              decoration: BoxDecoration(
                color: SakuColors.onRupi.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          const SizedBox(height: 22),
          for (var i = 0; i < 6; i++) ...[
            Row(
              children: [
                Expanded(
                  flex: 6,
                  child: Container(
                    height: 8,
                    decoration: BoxDecoration(
                      color: SakuColors.onRupi.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  flex: 3,
                  child: Container(
                    height: 8,
                    decoration: BoxDecoration(
                      color: SakuColors.onRupi.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
          ],
          const Spacer(),
          const Divider(color: SakuColors.border, height: 1),
          const SizedBox(height: 14),
          Row(
            children: [
              Container(
                width: 48,
                height: 10,
                decoration: BoxDecoration(
                  color: SakuColors.onRupi.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const Spacer(),
              Container(
                width: 72,
                height: 12,
                decoration: BoxDecoration(
                  color: SakuColors.onRupi.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
