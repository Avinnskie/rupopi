import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';

import '../../data/quick_log.dart';
import '../atoms/rupi_rive_mascot.dart';
import '../atoms/widget_minimal_charts.dart';

/// Pratinjau widget Catat Cepat minimalis dengan maskot Rupi besar di latar
/// belakang, grafik 7 hari hidup, tombol Voice menyala, dan 3 pintasan frosted
/// (sesuai Figma Bagian 09C/09D dan `widget_rupopi_quick_log.xml`).
class QuickLogWidgetPreview extends StatelessWidget {
  const QuickLogWidgetPreview({
    super.key,
    required this.state,
    required this.isHidden,
    required this.isDark,
    this.dailyExpenses7d = const [0, 0, 0, 0, 0, 0, 0],
    this.dailyLabels7d = const ['S', 'S', 'R', 'K', 'J', 'S', 'M'],
    this.onTogglePrivacy,
    this.onToggleTheme,
  });

  final QuickLogState state;
  final bool isHidden;
  final bool isDark;
  final List<int> dailyExpenses7d;
  final List<String> dailyLabels7d;
  final VoidCallback? onTogglePrivacy;
  final VoidCallback? onToggleTheme;

  @override
  Widget build(BuildContext context) {
    final bg = isDark ? const Color(0xFF0E0D11) : Colors.white;
    final border = isDark ? const Color(0xFF23202B) : const Color(0xFFEAE6E0);
    final pill = isDark
        ? const Color(0xFF17151E).withValues(alpha: 0.86)
        : const Color(0xFFF6F4F0).withValues(alpha: 0.88);
    final pillBorder = isDark
        ? const Color(0xFF332E40)
        : const Color(0xFFE3DDD3);
    final ink = isDark ? const Color(0xFFF6F1F8) : const Color(0xFF1D1922);
    final muted = isDark ? const Color(0xFF8E8899) : const Color(0xFF756E7F);

    final rupiMood = isHidden
        ? RupiMood.shy
        : (state.todayExpense > 0 ? RupiMood.celebrating : RupiMood.happy);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      width: double.infinity,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(25),
        child: Stack(
          children: [
            // Rupi besar lembut sebagai latar belakang di belakang sparkline & pil
            Positioned(
              right: -14,
              bottom: -6,
              child: IgnorePointer(
                child: Opacity(
                  opacity: isDark ? 0.24 : 0.28,
                  child: RupiInteractiveMascot(
                    width: 182,
                    height: 158,
                    mood: rupiMood,
                    interactive: false,
                    enableSound: false,
                    enableAutoBlink: false,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    'Keluar hari ini',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: muted,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w400,
                                      letterSpacing: 0.2,
                                    ),
                                  ),
                                ),
                                if (onTogglePrivacy != null) ...[
                                  const SizedBox(width: 4),
                                  GestureDetector(
                                    onTap: onTogglePrivacy,
                                    child: Padding(
                                      padding: const EdgeInsets.all(4),
                                      child: Icon(
                                        isHidden
                                            ? Icons.visibility_off_outlined
                                            : Icons.visibility_outlined,
                                        size: 14,
                                        color: muted,
                                      ),
                                    ),
                                  ),
                                ],
                                if (onToggleTheme != null)
                                  GestureDetector(
                                    onTap: onToggleTheme,
                                    child: Padding(
                                      padding: const EdgeInsets.all(4),
                                      child: Icon(
                                        isDark
                                            ? Icons.wb_sunny_rounded
                                            : Icons.dark_mode_rounded,
                                        size: 14,
                                        color: isDark ? SakuColors.rupi : muted,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                isHidden
                                    ? 'Rp ------'
                                    : SakuFormatters.rupiah(state.todayExpense),
                                style: TextStyle(
                                  color: ink,
                                  fontSize: 30,
                                  fontWeight: FontWeight.w300,
                                  letterSpacing: -0.9,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              isHidden
                                  ? 'Nominal disembunyikan'
                                  : 'Bulan ini keluar '
                                        '${SakuFormatters.compactRupiah(state.monthExpense)} · '
                                        'masuk ${SakuFormatters.compactRupiah(state.monthIncome)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: muted,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: const BoxDecoration(
                              color: SakuColors.rupi,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.mic_rounded,
                              size: 19,
                              color: Color(0xFF141218),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Suara',
                            style: TextStyle(
                              color: muted,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  WidgetMinimalSparkline(
                    values: dailyExpenses7d,
                    labels: dailyLabels7d,
                    isDark: isDark,
                    isHidden: isHidden,
                    height: 48,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      if (state.items.isEmpty)
                        Expanded(
                          child: Text(
                            'Sentuh mikrofon untuk catat lewat suara',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: muted,
                              fontSize: 11,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        )
                      else
                        for (final item in state.items.take(3))
                          Expanded(
                            child: Container(
                              height: 36,
                              margin: const EdgeInsets.only(right: 6),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                              decoration: BoxDecoration(
                                color: pill,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: pillBorder),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    item.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: ink,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w400,
                                      height: 1.05,
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    isHidden ? '---' : _shortAmount(item.amount),
                                    maxLines: 1,
                                    style: TextStyle(
                                      color: muted,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w400,
                                      height: 1.05,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: pill,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: pillBorder),
                        ),
                        child: Icon(Icons.add_rounded, size: 17, color: ink),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _shortAmount(num amount) {
    final rounded = amount.round();
    if (rounded >= 1000000) {
      return '${(rounded / 1000000).toStringAsFixed(1).replaceAll(RegExp(r'\.0$'), '')}jt';
    }
    if (rounded >= 1000) return '${rounded ~/ 1000}rb';
    return '$rounded';
  }
}
