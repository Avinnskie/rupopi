import 'package:flutter/material.dart';

import 'package:sakuflow/src/lib/app_theme.dart';
import '../atoms/index.dart';
import '../organisms/index.dart';

class WalletsTemplate extends StatelessWidget {
  const WalletsTemplate({super.key});

  @override
  Widget build(BuildContext context) {
    return AmbientGlowBackground(
      glowPrimary: SakuColors.cardYellow,
      glowSecondary: SakuColors.cardMint,
      glowAccent: SakuColors.cardBlue,
      child: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, viewport) {
            return Align(
              alignment: Alignment.topCenter,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: double.infinity,
                    minHeight: viewport.maxHeight,
                  ),
                  child: const WalletCardsDeck(),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
