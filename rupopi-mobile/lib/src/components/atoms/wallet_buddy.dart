import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';

/// Dompet kecil bermata, saudara Rupi, sebagai penanda satu dompet. Tidur
/// selama belum dipilih, lalu bangun.
///
/// Sengaja bukan logo bank atau e-wallet, karena Rupopi tidak tersambung ke
/// sana.
class WalletBuddy extends StatelessWidget {
  const WalletBuddy({
    super.key,
    required this.color,
    this.size = 44,
    this.isAwake = true,
  });

  final Color color;
  final double size;
  final bool isAwake;

  @override
  Widget build(BuildContext context) {
    final target = isAwake ? 1.0 : 0.0;
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: target),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        builder: (_, awake, _) => CustomPaint(
          size: Size(size, size * 0.86),
          painter: _BuddyPainter(color, awake),
        ),
      ),
    );
  }
}

class _BuddyPainter extends CustomPainter {
  const _BuddyPainter(this.color, this.awake);

  static const _asleep = Color(0xFFE3DDD6);
  static const _lid = Color(0xFF776E7E);

  final Color color;

  /// 0 tidur, 1 bangun.
  final double awake;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final body = RRect.fromRectAndCorners(
      Rect.fromLTWH(0, 0, w, h),
      topLeft: Radius.circular(w * 0.2),
      topRight: Radius.circular(w * 0.2),
      bottomLeft: Radius.circular(w * 0.3),
      bottomRight: Radius.circular(w * 0.3),
    );
    canvas
      ..drawRRect(body, Paint()..color = Color.lerp(_asleep, color, awake)!)
      ..save()
      ..clipRRect(body);
    final seam = Path()
      ..moveTo(0, h * 0.13)
      ..lineTo(w * 0.5, h * 0.37)
      ..lineTo(w, h * 0.13);
    canvas
      ..drawPath(
        seam,
        Paint()
          ..color = SakuColors.cream.withValues(alpha: 0.55 + 0.35 * awake)
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.055,
      )
      ..restore();

    for (final x in [0.31, 0.69]) {
      _eye(canvas, Offset(w * x, h * 0.66), w * 0.13);
    }
  }

  void _eye(Canvas canvas, Offset center, double radius) {
    if (awake < 0.3) {
      canvas.drawArc(
        Rect.fromCenter(
          center: center.translate(0, -radius * 0.3),
          width: radius * 1.9,
          height: radius * 1.5,
        ),
        0.35,
        2.44,
        false,
        Paint()
          ..color = _lid
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = radius * 0.34,
      );
      return;
    }
    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..scale(1, awake)
      ..drawCircle(Offset.zero, radius, Paint()..color = SakuColors.cream)
      ..drawCircle(Offset.zero, radius * 0.68, Paint()..color = SakuColors.onRupi)
      ..drawCircle(
        Offset(radius * 0.22, -radius * 0.24),
        radius * 0.2,
        Paint()..color = SakuColors.cream,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_BuddyPainter old) =>
      old.color != color || old.awake != awake;
}
