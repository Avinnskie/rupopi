import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';

import '../../data/savings_goal_model.dart';
import '../atoms/index.dart';

/// Ultra-clean, minimalist savings goal item with subtle icon tile, quiet
/// deadline/pace caption, slim animated progress bar, flush amount + percent,
/// and calm inline Setor pill.
class SavingsGoalCard extends StatelessWidget {
  const SavingsGoalCard({
    super.key,
    required this.goal,
    required this.onDeposit,
    this.onTap,
    this.onDelete,
    this.embedded = false,
  });

  final SavingsGoalModel goal;
  final VoidCallback onDeposit;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final pct = (goal.progress * 100).round();
    final suggested = goal.suggestedMonthlyDeposit;
    final daysLeft = goal.deadline?.difference(DateTime.now()).inDays;
    final isUrgent = !goal.isCompleted && daysLeft != null && daysLeft <= 7;

    final String subtitleText;
    final Color subtitleColor;
    if (goal.isCompleted) {
      subtitleText = 'Target tercapai';
      subtitleColor = SakuColors.positive;
    } else if (isUrgent) {
      subtitleText = daysLeft <= 0
          ? 'Tenggat terlewati'
          : 'Tenggat $daysLeft hari lagi';
      subtitleColor = SakuColors.danger;
    } else if (goal.deadline != null && suggested != null && suggested > 0) {
      subtitleText =
          '${SakuFormatters.shortDate(goal.deadline!)} - ${SakuFormatters.compactRupiah(suggested)}/bln';
      subtitleColor = SakuColors.inkMuted;
    } else if (goal.deadline != null) {
      subtitleText = SakuFormatters.shortDate(goal.deadline!);
      subtitleColor = SakuColors.inkMuted;
    } else {
      subtitleText = 'Target fleksibel';
      subtitleColor = SakuColors.inkMuted;
    }

    final content = InkWell(
      onTap: onTap ?? onDeposit,
      borderRadius: BorderRadius.circular(embedded ? 16 : 20),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: embedded ? 16 : 16,
          vertical: embedded ? 15 : 15,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CategoryAvatar(
                  icon: goal.icon,
                  color: goal.color,
                  assetPath: goal.assetPath,
                  size: 40,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        goal.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: SakuColors.ink,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        subtitleText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: subtitleColor,
                          fontSize: 11.5,
                          fontWeight:
                              isUrgent ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                BouncyTap(
                  onTap: onDeposit,
                  scaleDown: 0.94,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: SakuColors.softSurface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: SakuColors.border.withValues(alpha: 0.8),
                        width: 0.8,
                      ),
                    ),
                    child: const Text(
                      'Setor',
                      style: TextStyle(
                        color: SakuColors.ink,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: goal.progress),
                duration: const Duration(milliseconds: 550),
                curve: Curves.easeOutCubic,
                builder: (_, val, _) => LinearProgressIndicator(
                  value: val,
                  minHeight: 5,
                  backgroundColor: SakuColors.softSurface,
                  valueColor: AlwaysStoppedAnimation<Color>(goal.color),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: SakuFormatters.rupiah(goal.currentAmount),
                          style: const TextStyle(
                            color: SakuColors.ink,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                        TextSpan(
                          text:
                              ' / ${SakuFormatters.compactRupiah(goal.targetAmount)}',
                          style: const TextStyle(
                            color: SakuColors.inkMuted,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  goal.isCompleted ? 'Selesai' : '$pct%',
                  style: TextStyle(
                    color: goal.isCompleted
                        ? SakuColors.positive
                        : SakuColors.inkSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    if (embedded) return content;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: SakuColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: SakuColors.border),
      ),
      child: content,
    );
  }
}
