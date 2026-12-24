import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/finance_planner_engine.dart';
import 'package:sakuflow/src/lib/formatters.dart';

import '../atoms/index.dart';

/// "Check-in Mingguan" card: surfaces ONE clear weekly finding and ONE
/// lightweight action (mark as one-time event vs adopt into next week's plan).
class WeeklyCheckInCard extends StatelessWidget {
  const WeeklyCheckInCard({
    super.key,
    required this.insight,
    required this.onMarkOneTime,
    required this.onAdoptPlan,
  });

  final WeeklyCheckInInsight insight;
  final VoidCallback onMarkOneTime;
  final VoidCallback onAdoptPlan;

  @override
  Widget build(BuildContext context) {
    final accent =
        insight.isOverspend ? SakuColors.warning : SakuColors.positive;

    return GlassSurface(
      padding: const EdgeInsets.all(16),
      borderRadius: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: insight.isOverspend
                      ? SakuColors.pastelPeach
                      : SakuColors.pastelMint,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  insight.isOverspend
                      ? Icons.insights_rounded
                      : Icons.auto_awesome_rounded,
                  size: 17,
                  color: SakuColors.ink,
                ),
              ),
              const SizedBox(width: 9),
              const Expanded(
                child: Text(
                  'Check-in Mingguan',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: SakuColors.ink,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (insight.isOverspend)
                StatusBadge(
                  label: '+${SakuFormatters.compactRupiah(insight.deltaAmount)}',
                  color: accent,
                )
              else if (insight.voucherSavedThisWeek > 0)
                StatusBadge(
                  label:
                      'Hemat ${SakuFormatters.compactRupiah(insight.voucherSavedThisWeek)}',
                  color: SakuColors.positive,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            insight.isOverspend
                ? 'Biaya ${insight.categoryLabel} minggu ini ${SakuFormatters.rupiah(insight.deltaAmount)} lebih tinggi dari perkiraan.'
                : insight.headline,
            style: const TextStyle(
              color: SakuColors.ink,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            insight.isOverspend
                ? 'Tandai kejadian sekali saja, atau sesuaikan budget ${insight.categoryLabel} menjadi ${SakuFormatters.rupiah(insight.suggestedNextMonthlyBudget)}/bulan.'
                : insight.detail,
            style: const TextStyle(
              color: SakuColors.inkMuted,
              fontSize: 12,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: PillButton(
                  label: 'Sekali Saja',
                  variant: PillButtonVariant.light,
                  compact: true,
                  expand: true,
                  onPressed: onMarkOneTime,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PillButton(
                  label: insight.isOverspend
                      ? 'Sesuaikan Rencana'
                      : 'Jadikan Patokan',
                  variant: PillButtonVariant.darkSolid,
                  compact: true,
                  expand: true,
                  onPressed: onAdoptPlan,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
