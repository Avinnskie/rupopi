import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/finance_planner_engine.dart';
import 'package:sakuflow/src/lib/formatters.dart';

import '../atoms/index.dart';

extension SafeToSpendDisplay on SafeToSpendSummary {
  /// Kekurangan baru dianggap nyata kalau semua saldonya sudah diketahui.
  bool get isTight => isDeficit && !isIncomplete;

  String get amountLabel =>
      hasNoBalance ? 'Belum bisa dihitung' : SakuFormatters.rupiah(safeToSpend);
}

/// Memberi tahu bahwa hitungannya belum memakai semua dompet, sekaligus jalan
/// untuk melengkapinya. Tidak tampil kalau semua saldo sudah diisi.
class IncompleteBalanceNote extends StatelessWidget {
  const IncompleteBalanceNote({
    super.key,
    required this.unfilled,
    required this.onTap,
    this.margin = EdgeInsets.zero,
    this.isCompact = false,
  });

  /// Jumlah dompet yang saldonya belum diisi.
  final int unfilled;
  final VoidCallback onTap;
  final EdgeInsets margin;

  /// Satu baris pendek untuk kartu yang sempit.
  final bool isCompact;

  @override
  Widget build(BuildContext context) {
    if (unfilled == 0) return const SizedBox.shrink();
    return Padding(
      padding: margin,
      child: Semantics(
        button: true,
        child: BouncyTap(
          scaleDown: 0.98,
          onTap: onTap,
          child: Container(
            constraints: BoxConstraints(minHeight: isCompact ? 36 : 44),
            padding: EdgeInsets.symmetric(
              horizontal: isCompact ? 12 : 14,
              vertical: isCompact ? 7 : 11,
            ),
            decoration: BoxDecoration(
              color: SakuColors.rupiSoft,
              borderRadius: BorderRadius.circular(isCompact ? 999 : 16),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.hourglass_empty_rounded,
                  size: 16,
                  color: SakuColors.rupiDeep,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    isCompact
                        ? '$unfilled saldo belum diisi'
                        : 'Hitungan ini belum lengkap. $unfilled dompet belum '
                              'diisi saldonya, jadi hasilnya masih bisa '
                              'berubah.',
                    maxLines: isCompact ? 1 : null,
                    overflow: isCompact ? TextOverflow.ellipsis : null,
                    style: TextStyle(
                      color: SakuColors.ink,
                      fontSize: isCompact ? 12.5 : 13.5,
                      fontWeight: FontWeight.w600,
                      height: isCompact ? null : 1.4,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  'Isi',
                  style: TextStyle(
                    color: SakuColors.rupiDeep,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
