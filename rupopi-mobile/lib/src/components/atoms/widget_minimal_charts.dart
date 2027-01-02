import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';

/// Grafik garis melengkung minimalis untuk pratinjau widget di Pengaturan,
/// meniru persis gambar kanvas `RupopiWidgetChartRenderer.drawExpenseSparkline`.
class WidgetMinimalSparkline extends StatelessWidget {
  const WidgetMinimalSparkline({
    super.key,
    required this.values,
    required this.labels,
    required this.isDark,
    required this.isHidden,
    this.accent = SakuColors.rupi,
    this.height = 52,
  });

  final List<int> values;
  final List<String> labels;
  final bool isDark;
  final bool isHidden;
  final Color accent;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: height,
      child: CustomPaint(
        painter: _SparklinePainter(
          values: values,
          labels: labels,
          isDark: isDark,
          isHidden: isHidden,
          accent: accent,
        ),
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  const _SparklinePainter({
    required this.values,
    required this.labels,
    required this.isDark,
    required this.isHidden,
    required this.accent,
  });

  final List<int> values;
  final List<String> labels;
  final bool isDark;
  final bool isHidden;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final safe = values.length >= 2 ? values : const [0, 0, 0, 0, 0, 0, 0];
    final count = safe.length;
    const padLeft = 8.0;
    const padRight = 10.0;
    const padTop = 6.0;
    final labelSpace = labels.isNotEmpty ? 15.0 : 5.0;
    final chartBottom = size.height - labelSpace;
    final chartHeight = (chartBottom - padTop).clamp(12.0, double.infinity);
    final chartWidth = (size.width - padLeft - padRight).clamp(
      24.0,
      double.infinity,
    );

    final basePaint = Paint()
      ..color = isDark
          ? Colors.white.withValues(alpha: 0.12)
          : const Color(0xFF29222E).withValues(alpha: 0.1)
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(padLeft, chartBottom),
      Offset(size.width - padRight, chartBottom),
      basePaint,
    );

    final maxVal = isHidden ? 0 : safe.reduce(math.max);
    final stepX = chartWidth / math.max(1, count - 1);
    final points = [
      for (var i = 0; i < count; i++)
        Offset(
          padLeft + i * stepX,
          maxVal <= 0
              ? chartBottom - chartHeight * 0.22
              : chartBottom -
                    (0.14 + (safe[i] / maxVal).clamp(0.0, 1.0) * 0.82) *
                        chartHeight,
        ),
    ];

    final linePath = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 0; i < count - 1; i++) {
      final midX = (points[i].dx + points[i + 1].dx) / 2;
      linePath.cubicTo(
        midX,
        points[i].dy,
        midX,
        points[i + 1].dy,
        points[i + 1].dx,
        points[i + 1].dy,
      );
    }

    final fillPath = Path.from(linePath)
      ..lineTo(points.last.dx, chartBottom)
      ..lineTo(points.first.dx, chartBottom)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          accent.withValues(alpha: isDark ? 0.30 : 0.24),
          accent.withValues(alpha: 0),
        ],
      ).createShader(Rect.fromLTRB(0, padTop, size.width, chartBottom));
    canvas.drawPath(fillPath, fillPaint);

    canvas.drawPath(
      linePath,
      Paint()
        ..color = accent
        ..strokeWidth = 2.0
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    final last = points.last;
    canvas.drawCircle(
      last,
      6.0,
      Paint()..color = accent.withValues(alpha: isDark ? 0.26 : 0.22),
    );
    canvas.drawCircle(last, 2.8, Paint()..color = accent);

    if (labels.isNotEmpty) {
      final muted = isDark ? const Color(0xFF767082) : const Color(0xFF8D8696);
      final active = isDark ? const Color(0xFFE6E0EC) : const Color(0xFF29222E);
      for (var i = 0; i < count; i++) {
        final text = i < labels.length ? labels[i] : '';
        if (text.isEmpty) continue;
        final tp = TextPainter(
          text: TextSpan(
            text: text,
            style: TextStyle(
              color: i == count - 1 ? active : muted,
              fontSize: 8.5,
              fontWeight: FontWeight.w400,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(
          canvas,
          Offset(points[i].dx - tp.width / 2, size.height - tp.height),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_SparklinePainter old) =>
      old.isDark != isDark ||
      old.isHidden != isHidden ||
      old.accent != accent ||
      old.values.length != values.length ||
      !_listEq(old.values, values);

  static bool _listEq(List<int> a, List<int> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// Cincin progres minimalis untuk pratinjau widget Target & Tagihan.
class WidgetMinimalArcGauge extends StatelessWidget {
  const WidgetMinimalArcGauge({
    super.key,
    required this.percent,
    required this.isDark,
    this.accent = SakuColors.rupi,
    this.size = 92,
  });

  final int percent;
  final bool isDark;
  final Color accent;
  final double size;

  @override
  Widget build(BuildContext context) {
    final clamped = percent.clamp(0, 100);
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _ArcGaugePainter(
          percent: clamped,
          isDark: isDark,
          accent: accent,
        ),
        child: Center(
          child: Text(
            '$clamped%',
            style: TextStyle(
              color: isDark ? const Color(0xFFF6F1F8) : const Color(0xFF1D1922),
              fontSize: 20,
              fontWeight: FontWeight.w300,
              letterSpacing: -0.5,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}

class _ArcGaugePainter extends CustomPainter {
  const _ArcGaugePainter({
    required this.percent,
    required this.isDark,
    required this.accent,
  });

  final int percent;
  final bool isDark;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const stroke = 5.5;
    final inset = stroke + 5;
    final rect = Rect.fromLTRB(
      inset,
      inset,
      size.width - inset,
      size.height - inset,
    );

    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2,
      false,
      Paint()
        ..color = isDark ? const Color(0xFF221F2B) : const Color(0xFFECE8E2)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );

    final tickPaint = Paint()
      ..color = isDark
          ? Colors.white.withValues(alpha: 0.15)
          : const Color(0xFF29222E).withValues(alpha: 0.13)
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.round;
    final r1 = size.width / 2 - inset - 5.5;
    final r2 = r1 - 3;
    for (var deg = 0; deg < 360; deg += 15) {
      final rad = deg * math.pi / 180;
      canvas.drawLine(
        Offset(center.dx + r1 * math.cos(rad), center.dy + r1 * math.sin(rad)),
        Offset(center.dx + r2 * math.cos(rad), center.dy + r2 * math.sin(rad)),
        tickPaint,
      );
    }

    if (percent > 0) {
      final sweep = math.max(12.0, percent * 3.6) * math.pi / 180;
      canvas.drawArc(
        rect,
        -math.pi / 2,
        sweep,
        false,
        Paint()
          ..color = accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_ArcGaugePainter old) =>
      old.percent != percent || old.isDark != isDark || old.accent != accent;
}

/// Strip 5 lingkaran hari minimalis untuk pratinjau widget Streak.
class WidgetMinimalStreakStrip extends StatelessWidget {
  const WidgetMinimalStreakStrip({
    super.key,
    required this.mask,
    required this.labels,
    required this.showLabels,
    required this.isDark,
    this.accent = SakuColors.rupi,
    this.showConnector = false,
  });

  final String mask;
  final List<String> labels;
  final bool showLabels;
  final bool isDark;
  final Color accent;
  final bool showConnector;

  @override
  Widget build(BuildContext context) {
    final muted = isDark ? const Color(0xFF7D7789) : const Color(0xFF857E8F);
    final active = isDark ? const Color(0xFFF6F1F8) : const Color(0xFF1D1922);
    final pending = isDark ? const Color(0xFF353042) : const Color(0xFFDCD5C7);
    final pendingFill = isDark
        ? const Color(0xFF111016)
        : const Color(0xFFFFFDF9);
    final connectorColor = isDark
        ? const Color(0xFF2B2736)
        : const Color(0xFFEAE1CA);
    final circleSize = showLabels ? 22.0 : 20.0;

    final row = Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List.generate(5, (i) {
        final done = i < mask.length && mask[i] == '1';
        final isToday = i == 4;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: circleSize,
              height: circleSize,
              decoration: BoxDecoration(
                color: done ? accent : (showConnector ? pendingFill : Colors.transparent),
                shape: BoxShape.circle,
                border: done
                    ? null
                    : Border.all(
                        color: isToday ? accent : pending,
                        width: isToday ? 1.8 : 1.4,
                      ),
              ),
              child: done
                  ? Icon(
                      Icons.check_rounded,
                      size: showLabels ? 13 : 12,
                      color: const Color(0xFF141218),
                    )
                  : isToday
                  ? Center(
                      child: Container(
                        width: 4.5,
                        height: 4.5,
                        decoration: BoxDecoration(
                          color: accent,
                          shape: BoxShape.circle,
                        ),
                      ),
                    )
                  : null,
            ),
            if (showLabels) ...[
              const SizedBox(height: 5),
              Text(
                i < labels.length ? labels[i] : '',
                style: TextStyle(
                  color: isToday ? active : muted,
                  fontSize: 10,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ],
        );
      }),
    );

    if (!showConnector) return row;

    return Stack(
      alignment: Alignment.topCenter,
      children: [
        Positioned(
          left: circleSize / 2,
          right: circleSize / 2,
          top: (circleSize / 2) - 1.2,
          child: Container(
            height: 2.4,
            decoration: BoxDecoration(
              color: connectorColor,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        ),
        row,
      ],
    );
  }
}
