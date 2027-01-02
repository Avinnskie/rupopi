import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/finance_planner_engine.dart';

import '../atoms/index.dart';
import '../molecules/index.dart';
import 'social_share_studio_page.dart';

/// Minimalist Streak Detail & Interactive Mood Preview sheet opened when
/// tapping `LoggingStreakCard` on Beranda.
class StreakDetailPage extends StatefulWidget {
  const StreakDetailPage({super.key, required this.streak, this.onLogNow});

  final LoggingStreakSummary streak;
  final VoidCallback? onLogNow;

  static Future<void> open(
    BuildContext context, {
    required LoggingStreakSummary streak,
    VoidCallback? onLogNow,
  }) => SakuPage.open<void>(
    context,
    (_) => StreakDetailPage(streak: streak, onLogNow: onLogNow),
  );

  @override
  State<StreakDetailPage> createState() => _StreakDetailPageState();
}

class _StreakDetailPageState extends State<StreakDetailPage> {
  LoggingStreakStatus? _previewStatus;

  static const _statusChoices = <(LoggingStreakStatus, String)>[
    (LoggingStreakStatus.onFire, 'Aktif'),
    (LoggingStreakStatus.atRisk, 'Hampir Putus'),
    (LoggingStreakStatus.freshStart, 'Mulai'),
    (LoggingStreakStatus.broken, 'Putus'),
  ];

  @override
  Widget build(BuildContext context) {
    final streak = widget.streak;
    final activeChip = _previewStatus ?? streak.status;
    final canLogNow = !streak.loggedToday && widget.onLogNow != null;

    return SakuPage(
      title: 'Streak Catat',
      trailing: RoundIconButton(
        icon: Icons.ios_share_rounded,
        label: 'Bagikan streak',
        onTap: () => SocialShareStudioPage.openStreak(context, streak: streak),
      ),
      footer: canLogNow
          ? PillButton(
              label: 'Catat Transaksi Hari Ini',
              expand: true,
              onPressed: () {
                Navigator.of(context).pop();
                widget.onLogNow!();
              },
            )
          : PillButton(
              label: 'Bagikan Streak',
              icon: Icons.ios_share_rounded,
              expand: true,
              onPressed: () =>
                  SocialShareStudioPage.openStreak(context, streak: streak),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            streak.loggedToday
                ? 'Hari ini sudah tercatat, Rupi senang!'
                : 'Catat 1 transaksi hari ini biar aman',
            style: const TextStyle(
              color: SakuColors.inkMuted,
              fontSize: 14,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
          LoggingStreakCard(
            streak: streak,
            previewStatusOverride: _previewStatus,
          ),
          const SizedBox(height: 14),

          // Interactive 4-State Mood Switcher
          Row(
            children: [
              const Text(
                'Ekspresi kartu',
                style: TextStyle(
                  color: SakuColors.inkMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _previewStatus == null ? 'Status saat ini' : 'Mode pratinjau',
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: SakuColors.inkMuted,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _statusChoices.map((choice) {
                final status = choice.$1;
                final label = choice.$2;
                final isSelected = activeChip == status;
                final isActual = streak.status == status;

                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: BouncyTap(
                    scaleDown: 0.95,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _previewStatus = isActual ? null : status;
                      });
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? SakuColors.inkFill
                            : SakuColors.softSurface,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isActual) ...[
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? SakuColors.lime
                                    : SakuColors.positive,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                          ],
                          Text(
                            label,
                            style: TextStyle(
                              color: isSelected
                                  ? Colors.white
                                  : SakuColors.inkSecondary,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 16),

          // Minimalist 3-Column Streak Metrics
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            decoration: BoxDecoration(
              color: SakuColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: SakuColors.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _StatMetric(
                    label: 'Streak',
                    value: '${streak.currentStreakDays} hari',
                  ),
                ),
                Container(width: 1, height: 28, color: SakuColors.border),
                Expanded(
                  child: _StatMetric(
                    label: 'Rekor',
                    value: '${streak.longestStreakDays} hari',
                  ),
                ),
                Container(width: 1, height: 28, color: SakuColors.border),
                Expanded(
                  child: _StatMetric(
                    label: 'Total Aktif',
                    value: '${streak.totalActiveDays} hari',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatMetric extends StatelessWidget {
  const _StatMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: SakuColors.ink,
            fontSize: 15,
            fontWeight: FontWeight.w800,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: SakuColors.inkMuted,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
