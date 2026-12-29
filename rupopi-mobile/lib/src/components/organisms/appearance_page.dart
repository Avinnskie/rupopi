import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_theme.dart';

import '../molecules/index.dart';
import '../providers/appearance_provider.dart';

/// Memilih tampilan terang, gelap, atau mengikuti pengaturan HP.
class AppearancePage extends StatelessWidget {
  const AppearancePage({super.key});

  static Future<void> open(BuildContext context) =>
      SakuPage.open<void>(context, (_) => const AppearancePage());

  @override
  Widget build(BuildContext context) {
    final appearance = context.watch<AppearanceProvider>();
    return SakuPage(
      title: 'Tampilan',
      child: FormGroup(
        children: [
          for (final mode in AppearanceMode.values)
            _ModeRow(
              mode: mode,
              selected: mode == appearance.mode,
              onTap: () => appearance.select(mode),
            ),
        ],
      ),
    );
  }
}

class _ModeRow extends StatelessWidget {
  const _ModeRow({
    required this.mode,
    required this.selected,
    required this.onTap,
  });

  final AppearanceMode mode;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(
                switch (mode) {
                  AppearanceMode.system => Icons.smartphone_rounded,
                  AppearanceMode.light => Icons.light_mode_outlined,
                  AppearanceMode.dark => Icons.dark_mode_outlined,
                },
                size: 20,
                color: SakuColors.inkSecondary,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  mode.label,
                  style: TextStyle(
                    color: SakuColors.ink,
                    fontSize: 15,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ),
              RadioMark(selected: selected),
            ],
          ),
        ),
      ),
    );
  }
}
