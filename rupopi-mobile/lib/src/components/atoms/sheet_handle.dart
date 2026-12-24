import 'package:flutter/material.dart';

import 'package:sakuflow/src/lib/app_theme.dart';

class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key, this.onDark = false});

  final bool onDark;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 40,
        height: 4.5,
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: onDark
              ? Colors.white.withValues(alpha: 0.22)
              : SakuColors.lightBorder,
          borderRadius: BorderRadius.circular(999),
        ),
      ),
    );
  }
}
