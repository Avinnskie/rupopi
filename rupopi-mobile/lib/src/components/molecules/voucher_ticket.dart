import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/voucher_insight.dart';

import '../atoms/index.dart';

/// Warna, ikon, dan raut Rupi untuk tiap kesimpulan voucher.
extension VoucherOutcomeStyle on VoucherOutcome {
  Color get tint => switch (this) {
    VoucherOutcome.saving => SakuColors.pastelMint,
    VoucherOutcome.notSaving => SakuColors.pastelPeach,
    _ => SakuColors.rupiSoft,
  };

  Color get accent => switch (this) {
    VoucherOutcome.saving => SakuColors.positive,
    VoucherOutcome.notSaving => SakuColors.warning,
    _ => SakuColors.rupiDeep,
  };

  IconData get icon => switch (this) {
    VoucherOutcome.saving => Icons.check_rounded,
    VoucherOutcome.even => Icons.drag_handle_rounded,
    VoucherOutcome.notSaving => Icons.priority_high_rounded,
    VoucherOutcome.unknown => Icons.hourglass_empty_rounded,
  };

  RupiMood get mood => switch (this) {
    VoucherOutcome.saving => RupiMood.celebrating,
    VoucherOutcome.notSaving => RupiMood.cautious,
    _ => RupiMood.wink,
  };
}

/// Tiket voucher: potongannya di badan tiket, jawabannya di sobekannya.
class VoucherTicket extends StatefulWidget {
  const VoucherTicket({super.key, required this.insight, this.onTap});

  final VoucherInsight insight;
  final VoidCallback? onTap;

  @override
  State<VoucherTicket> createState() => _VoucherTicketState();
}

class _VoucherTicketState extends State<VoucherTicket> {
  final _bodyKey = GlobalKey();

  VoucherInsight get insight => widget.insight;

  /// Letak garis sobekan. Dibaca saat menggambar, setelah tinggi badan tiket
  /// diketahui. Mengembalikan 0 bila layout belum siap agar tidak memicu
  /// `RenderBox was not laid out`.
  double _seam() {
    final obj = _bodyKey.currentContext?.findRenderObject();
    if (obj is RenderBox && obj.hasSize) {
      return obj.size.height;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final onTap = widget.onTap;
    return Semantics(
      button: onTap != null,
      hint: onTap == null ? null : 'Lihat rincian voucher',
      child: BouncyTap(
        scaleDown: 0.98,
        onTap: onTap,
        child: CustomPaint(
          painter: _TicketPainter(color: insight.outcome.tint, seam: _seam),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              KeyedSubtree(key: _bodyKey, child: _body()),
              VoucherVerdict(insight: insight, showChevron: onTap != null),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 18, 14, 16),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hemat dari ${insight.items.length} voucher',
                  style: const TextStyle(
                    color: SakuColors.inkSecondary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    SakuFormatters.rupiah(insight.saved),
                    style: const TextStyle(
                      color: SakuColors.ink,
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1,
                      height: 1.2,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  // Spasi tak terputus, supaya "Rp" tidak terpisah dari angkanya.
                  '${SakuFormatters.rupiah(insight.originalPrice)} '
                          'jadi ${SakuFormatters.rupiah(insight.paid)}'
                      .replaceAll('Rp ', 'Rp\u00A0'),
                  style: const TextStyle(
                    color: SakuColors.inkSecondary,
                    fontSize: 13.5,
                    height: 1.4,
                    fontWeight: FontWeight.w500,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          IgnorePointer(
            child: RupiInteractiveMascot(
              width: 88,
              height: 78,
              mood: insight.outcome.mood,
              interactive: false,
            ),
          ),
        ],
      ),
    );
  }
}

/// Kesimpulan voucher beserta alasannya.
class VoucherVerdict extends StatelessWidget {
  const VoucherVerdict({
    super.key,
    required this.insight,
    this.showChevron = false,
  });

  final VoucherInsight insight;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final outcome = insight.outcome;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 14, 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: outcome.accent,
              shape: BoxShape.circle,
            ),
            child: Icon(outcome.icon, size: 17, color: SakuColors.surface),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  insight.title,
                  style: const TextStyle(
                    color: SakuColors.ink,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  insight.reason.replaceAll('Rp ', 'Rp\u00A0'),
                  style: const TextStyle(
                    color: SakuColors.inkSecondary,
                    fontSize: 13.5,
                    height: 1.45,
                    fontWeight: FontWeight.w500,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          if (showChevron) ...[
            const SizedBox(width: 6),
            const Padding(
              padding: EdgeInsets.only(top: 2),
              child: Icon(
                Icons.chevron_right_rounded,
                size: 22,
                color: SakuColors.inkSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Badan tiket dengan lekukan di kedua ujung garis sobekan.
class _TicketPainter extends CustomPainter {
  const _TicketPainter({required this.color, required this.seam});

  static const _notch = 9.0;

  final Color color;
  final double Function() seam;

  @override
  void paint(Canvas canvas, Size size) {
    final rawY = seam();
    final y = rawY > 0 && rawY < size.height ? rawY : size.height * 0.52;
    final notches = Path()
      ..addOval(Rect.fromCircle(center: Offset(0, y), radius: _notch))
      ..addOval(Rect.fromCircle(center: Offset(size.width, y), radius: _notch));
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRRect(
          RRect.fromRectAndRadius(
            Offset.zero & size,
            const Radius.circular(24),
          ),
        ),
        notches,
      ),
      Paint()..color = color,
    );

    final dash = Paint()
      ..color = SakuColors.ink.withValues(alpha: 0.22)
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    const inset = 18.0;
    final width = size.width - inset * 2;
    final count = (width / 9).floor();
    for (var i = 0; i < count; i++) {
      final x = inset + width / count * (i + 0.25);
      canvas.drawLine(Offset(x, y), Offset(x + width / count * 0.5, y), dash);
    }
  }

  @override
  bool shouldRepaint(_TicketPainter oldDelegate) => true;
}
