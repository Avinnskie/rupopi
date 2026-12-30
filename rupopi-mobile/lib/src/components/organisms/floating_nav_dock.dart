import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';

import '../atoms/bouncy_tap.dart';

class FloatingNavItem {
  const FloatingNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    this.isCenterAction = false,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool isCenterAction;
}

/// Floating crisp-white pill navigation bar with Electric Lime active capsule,
/// prominent circular center Scan AI button, and a dedicated detached Mic
/// button on the right for one-tap voice recording.
class FloatingNavDock extends StatelessWidget {
  const FloatingNavDock({
    super.key,
    required this.currentIndex,
    required this.onSelected,
    this.onCenterLongPress,
    this.onVoiceTap,
    this.canScan = true,
  });

  final int currentIndex;
  final ValueChanged<int> onSelected;
  final VoidCallback? onCenterLongPress;
  final VoidCallback? onVoiceTap;

  /// Tanpa pemindai struk, tombol tengahnya menjadi tombol mencatat.
  final bool canScan;

  static const List<FloatingNavItem> items = [
    FloatingNavItem(
      icon: Icons.home_outlined,
      activeIcon: Icons.home_outlined,
      label: 'Beranda',
    ),
    FloatingNavItem(
      icon: Icons.savings_outlined,
      activeIcon: Icons.savings_rounded,
      label: 'Rencana',
    ),
    FloatingNavItem(
      icon: Icons.center_focus_weak_rounded,
      activeIcon: Icons.center_focus_strong_rounded,
      label: 'Scan AI',
      isCenterAction: true,
    ),
    FloatingNavItem(
      icon: Icons.account_balance_wallet_outlined,
      activeIcon: Icons.account_balance_wallet_rounded,
      label: 'Dompet',
    ),
    FloatingNavItem(
      icon: Icons.person_outline_rounded,
      activeIcon: Icons.person_rounded,
      label: 'Profil',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final hasVoiceButton = onVoiceTap != null;

    final navPill = Container(
      padding: EdgeInsets.symmetric(
        horizontal: hasVoiceButton ? 5 : 8,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: SakuColors.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: SakuColors.border, width: 1),
        boxShadow: [
          BoxShadow(
            color: SakuColors.shadow.withValues(alpha: 0.08),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: List.generate(items.length, (index) {
          final item = items[index];
          final isSelected = index == currentIndex;

          if (item.isCenterAction) {
            final centerSize = hasVoiceButton ? 44.0 : 50.0;
            final label = canScan ? item.label : 'Catat';
            return Semantics(
              label: label,
              selected: isSelected,
              button: true,
              child: Tooltip(
                message: label,
                child: BouncyTap(
                  onTap: () => onSelected(index),
                  onLongPress: onCenterLongPress,
                  scaleDown: 0.88,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    width: centerSize,
                    height: centerSize,
                    decoration: BoxDecoration(
                      color: isSelected ? SakuColors.inkFill : SakuColors.lime,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: (isSelected
                                  ? SakuColors.shadow
                                  : SakuColors.rupiShadow)
                              .withValues(alpha: 0.25),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Icon(
                      !canScan
                          ? Icons.add_rounded
                          : isSelected
                          ? item.activeIcon
                          : item.icon,
                      size: hasVoiceButton ? 20 : 22,
                      color: isSelected ? SakuColors.lime : SakuColors.onRupi,
                    ),
                  ),
                ),
              ),
            );
          }

          return Expanded(
            child: Semantics(
              label: item.label,
              selected: isSelected,
              button: true,
              child: Tooltip(
                message: item.label,
                child: BouncyTap(
                  onTap: () => onSelected(index),
                  scaleDown: 0.88,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    margin: EdgeInsets.symmetric(
                      horizontal: hasVoiceButton ? 1 : 2,
                    ),
                    padding: EdgeInsets.symmetric(
                      vertical: 6,
                      horizontal: hasVoiceButton ? 2 : 6,
                    ),
                    decoration: BoxDecoration(
                      color:
                          isSelected ? SakuColors.lime : Colors.transparent,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isSelected ? item.activeIcon : item.icon,
                          size: 19,
                          color: isSelected
                              ? SakuColors.onRupi
                              : SakuColors.inkMuted,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isSelected
                                ? SakuColors.onRupi
                                : SakuColors.inkMuted,
                            fontSize: hasVoiceButton ? 9.5 : 10,
                            fontWeight: isSelected
                                ? FontWeight.w800
                                : FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          hasVoiceButton ? 12 : 18,
          0,
          hasVoiceButton ? 12 : 18,
          12,
        ),
        child: hasVoiceButton
            ? Row(
                children: [
                  Expanded(child: navPill),
                  const SizedBox(width: 8),
                  Semantics(
                    label: 'Catat Suara',
                    button: true,
                    child: Tooltip(
                      message: 'Catat Suara',
                      child: BouncyTap(
                        onTap: onVoiceTap,
                        scaleDown: 0.86,
                        child: Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: SakuColors.inkFill,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: SakuColors.lime.withValues(alpha: 0.45),
                              width: 1.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: SakuColors.shadow.withValues(alpha: 0.18),
                                blurRadius: 18,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.mic_rounded,
                            size: 23,
                            color: SakuColors.lime,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              )
            : navPill,
      ),
    );
  }
}
