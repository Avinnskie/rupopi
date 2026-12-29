import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';

import '../../data/category_catalog.dart';
import '../atoms/index.dart';

/// Editorial SakuFlow spending insight strip with warm terracotta accent &
/// automatic fallback when current month spending is 0 while older expenses exist.
class SpendingSummaryCard extends StatelessWidget {
  const SpendingSummaryCard({
    super.key,
    required this.monthlyExpense,
    required this.totalAllExpense,
    required this.topCategoryIds,
    required this.alertCount,
    required this.onTap,
  });

  final double monthlyExpense;
  final double totalAllExpense;
  final List<String> topCategoryIds;
  final int alertCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final showAllTimeFallback = monthlyExpense == 0 && totalAllExpense > 0;
    final displayAmount = showAllTimeFallback ? totalAllExpense : monthlyExpense;
    final visibleCats = topCategoryIds.take(3).toList();
    final overflowCount = (topCategoryIds.length - visibleCats.length).clamp(0, 99);
    final totalPills = visibleCats.length + (overflowCount > 0 ? 1 : 0);
    final stackWidth = totalPills > 0 ? 32.0 + (totalPills - 1) * 20.0 : 0.0;

    return GlassSurface(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      borderRadius: 22,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: SakuColors.pastelLemon,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.pie_chart_outline_rounded,
              size: 22,
              color: SakuColors.rupiDeep,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  showAllTimeFallback
                      ? 'Total pengeluaran tercatat'
                      : 'Pengeluaran bulan ini',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: SakuColors.inkSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  SakuFormatters.rupiah(displayAmount),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: SakuColors.ink,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          if (visibleCats.isNotEmpty) ...[
            const SizedBox(width: 8),
            SizedBox(
              width: stackWidth,
              height: 32,
              child: Stack(
                alignment: Alignment.centerRight,
                children: [
                  for (var i = 0; i < visibleCats.length; i++)
                    Positioned(
                      right: (visibleCats.length - 1 - i) * 20.0 +
                          (overflowCount > 0 ? 20.0 : 0.0),
                      child: _MiniCatDot(
                        category: CategoryCatalog.byId(visibleCats[i]),
                      ),
                    ),
                  if (overflowCount > 0)
                    Positioned(
                      right: 0,
                      child: Container(
                        width: 30,
                        height: 30,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: SakuColors.softSurface,
                          shape: BoxShape.circle,
                          border: Border.all(color: SakuColors.surface, width: 2),
                        ),
                        child: Text(
                          '+$overflowCount',
                          style: const TextStyle(
                            color: SakuColors.ink,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ] else
            const Icon(
              Icons.arrow_forward_ios_rounded,
              color: SakuColors.inkMuted,
              size: 15,
            ),
        ],
      ),
    );
  }
}

class _MiniCatDot extends StatelessWidget {
  const _MiniCatDot({required this.category});

  final FinanceCategory category;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: category.color.withValues(alpha: 0.16),
        shape: BoxShape.circle,
        border: Border.all(color: SakuColors.surface, width: 2),
      ),
      child: category.assetPath != null
          ? ClipOval(
              child: Image.asset(
                category.assetPath!,
                width: 28,
                height: 28,
                fit: BoxFit.cover,
                filterQuality: FilterQuality.medium,
              ),
            )
          : Icon(category.icon, size: 14, color: category.color),
    );
  }
}
