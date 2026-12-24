import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';

/// Custom geometric SakuFlow pocket + flow mark.
class SakuLogo extends StatelessWidget {
  const SakuLogo({super.key, this.size = 38});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [SakuColors.pineLight, SakuColors.pineDeep],
        ),
        borderRadius: BorderRadius.circular(size * 0.32),
        boxShadow: [
          BoxShadow(
            color: SakuColors.pine.withValues(alpha: 0.22),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: CustomPaint(
        painter: _SakuLogoPainter(),
      ),
    );
  }
}

class _SakuLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Stylized folded pocket wave
    final pocketPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.085
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()
      ..moveTo(w * 0.26, h * 0.42)
      ..lineTo(w * 0.26, h * 0.62)
      ..quadraticBezierTo(w * 0.26, h * 0.74, w * 0.38, h * 0.74)
      ..lineTo(w * 0.64, h * 0.74)
      ..quadraticBezierTo(w * 0.74, h * 0.74, w * 0.74, h * 0.62)
      ..lineTo(w * 0.74, h * 0.44)
      ..quadraticBezierTo(w * 0.56, h * 0.54, w * 0.26, h * 0.42);
    canvas.drawPath(path, pocketPaint);

    // Warm gold coin accent rising from pocket
    final coinPaint = Paint()
      ..color = SakuColors.gold
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(w * 0.62, h * 0.30), w * 0.11, coinPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
