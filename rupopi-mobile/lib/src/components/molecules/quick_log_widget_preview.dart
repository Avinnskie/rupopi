import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';

import '../../data/quick_log.dart';

/// Contoh widget Catat Cepat dengan isi tombol yang sebenarnya. Temanya dipilih
/// di widgetnya, jadi warnanya tidak mengikuti tema aplikasi.
class QuickLogWidgetPreview extends StatelessWidget {
  const QuickLogWidgetPreview({
    super.key,
    required this.state,
    required this.isHidden,
    required this.isDark,
  });

  final QuickLogState state;
  final bool isHidden;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final ink = isDark ? Colors.white : SakuColors.onRupi;
    final muted = isDark ? const Color(0xFFB9ADBF) : const Color(0xFF716878);
    final accent = isDark ? SakuColors.lime : SakuColors.onRupi;
    final line = isDark ? const Color(0xFF3A3043) : const Color(0xFFECE8E4);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF1D1721), Color(0xFF221B27), Color(0xFF2C2333)]
              : const [Color(0xFFFFFFFF), Color(0xFFF2FAFF), Color(0xFFFFF3D9)],
        ),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Keluar hari ini',
            style: TextStyle(
              color: muted,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    isHidden
                        ? 'Rp ------'
                        : SakuFormatters.rupiah(state.todayExpense),
                    style: TextStyle(
                      color: ink,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF2F2736)
                      : const Color(0xFFFFF1CF),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Nominal lain',
                  style: TextStyle(
                    color: accent,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            isHidden
                ? 'Nominal disembunyikan'
                : 'Bulan ini masuk '
                      '${SakuFormatters.compactRupiah(state.monthIncome)}, '
                      'keluar ${SakuFormatters.compactRupiah(state.monthExpense)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: muted,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (state.items.isEmpty)
                Expanded(
                  flex: 3,
                  child: Text(
                    'Catat sekali di Rupopi, tombol cepatnya muncul di sini',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: muted, fontSize: 11.5),
                  ),
                ),
              for (final item in state.items)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: _Tile(
                      color: isDark
                          ? const Color(0xFF2C2432)
                          : Colors.white.withValues(alpha: 0.92),
                      border: isDark ? const Color(0xFF40354A) : line,
                      children: [
                        Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: ink,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (!isHidden)
                          Text(
                            SakuFormatters.rupiah(item.amount.toDouble()),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: muted,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              Expanded(
                child: _Tile(
                  color: isDark ? const Color(0xFF3B2F1C) : SakuColors.lime,
                  border: isDark
                      ? SakuColors.lime.withValues(alpha: 0.35)
                      : const Color(0xFFF0B02E),
                  children: [
                    Icon(Icons.mic_rounded, size: 19, color: accent),
                    Text(
                      'Suara',
                      maxLines: 1,
                      style: TextStyle(
                        color: accent,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.color,
    required this.border,
    required this.children,
  });

  final Color color;
  final Color border;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    height: 50,
    padding: const EdgeInsets.symmetric(horizontal: 5),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(15),
      border: Border.all(color: border),
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: children,
    ),
  );
}
