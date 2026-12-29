import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';

class SegmentedPill<T> extends StatelessWidget {
  const SegmentedPill({
    super.key,
    required this.items,
    required this.selected,
    required this.onChanged,
    this.onDark = false,
    this.badges = const {},
  });

  final List<({T value, String label})> items;
  final T selected;
  final ValueChanged<T> onChanged;
  final bool onDark;

  /// Optional per-segment numeric alert badges (e.g., `1` on Budget tab when a
  /// spending limit is reached). Only counts > 0 are shown.
  final Map<T, int> badges;

  @override
  Widget build(BuildContext context) {
    final isDense = items.length >= 4;
    return Container(
      padding: EdgeInsets.all(isDense ? 3 : 4),
      decoration: BoxDecoration(
        color: onDark ? SakuColors.surface : SakuColors.softSurface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: SakuColors.border, width: 1),
      ),
      child: Row(
        children: items.map((item) {
          final isSelected = item.value == selected;
          final badgeCount = badges[item.value] ?? 0;
          return Expanded(
            child: GestureDetector(
              onTap: () => onChanged(item.value),
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                padding: EdgeInsets.symmetric(
                  vertical: 8.5,
                  horizontal: isDense ? 4 : 8,
                ),
                decoration: BoxDecoration(
                  color: isSelected ? SakuColors.lime : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        item.label,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: isDense ? 11.5 : 12.5,
                          fontWeight:
                              isSelected ? FontWeight.w800 : FontWeight.w600,
                          color: isSelected
                              ? SakuColors.onRupi
                              : SakuColors.inkMuted,
                          letterSpacing: isDense ? -0.2 : 0,
                        ),
                      ),
                    ),
                    if (badgeCount > 0) ...[
                      const SizedBox(width: 4),
                      Semantics(
                        container: true,
                        label: '$badgeCount peringatan pada ${item.label}',
                        excludeSemantics: true,
                        child: Container(
                          constraints: const BoxConstraints(
                            minWidth: 16,
                            minHeight: 16,
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: SakuColors.dangerFill,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            badgeCount > 9 ? '9+' : '$badgeCount',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              height: 1.0,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
