import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';

import '../atoms/bouncy_tap.dart';

/// Baris atas onboarding: kembali, seberapa jauh, dan aksi untuk melewati.
class SetupTopBar extends StatelessWidget {
  const SetupTopBar({
    super.key,
    required this.progress,
    this.onBack,
    this.actionLabel,
    this.onAction,
  });

  /// 0 sampai 1.
  final double progress;
  final VoidCallback? onBack;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    // Lebar kiri dan kanan disamakan supaya garisnya tetap di tengah.
    const side = 88.0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Row(
        children: [
          SizedBox(
            width: side,
            height: 44,
            child: onBack == null
                ? null
                : Align(
                    alignment: Alignment.centerLeft,
                    child: Semantics(
                      button: true,
                      label: 'Kembali',
                      child: BouncyTap(
                        scaleDown: 0.9,
                        onTap: onBack,
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: const BoxDecoration(
                            color: SakuColors.softSurface,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.arrow_back_rounded,
                            size: 20,
                            color: SakuColors.ink,
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
          Expanded(
            child: Center(
              child: Semantics(
                label: 'Sudah ${(progress * 100).round()} persen',
                child: Container(
                  width: 88,
                  height: 5,
                  alignment: Alignment.centerLeft,
                  decoration: BoxDecoration(
                    color: SakuColors.border,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: AnimatedFractionallySizedBox(
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    widthFactor: progress,
                    child: Container(
                      decoration: BoxDecoration(
                        color: SakuColors.ink,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            width: side,
            height: 44,
            child: actionLabel == null
                ? null
                : Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: onAction,
                      style: TextButton.styleFrom(
                        foregroundColor: SakuColors.inkSecondary,
                        minimumSize: const Size(44, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                      ),
                      child: FittedBox(
                        child: Text(
                          actionLabel!,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
