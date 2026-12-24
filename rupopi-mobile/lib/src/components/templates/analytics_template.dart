import 'package:flutter/material.dart';

import 'package:sakuflow/src/lib/app_theme.dart';
import '../atoms/index.dart';
import '../organisms/index.dart';

class AnalyticsTemplate extends StatelessWidget {
  const AnalyticsTemplate({super.key});

  @override
  Widget build(BuildContext context) {
    return const AmbientGlowBackground(
      glowPrimary: SakuColors.cardBlue,
      glowSecondary: SakuColors.cardMint,
      child: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          child: CashflowAnalyticsSection(),
        ),
      ),
    );
  }
}
