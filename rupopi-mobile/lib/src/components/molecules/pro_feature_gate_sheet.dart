import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/feature_environment.dart';

import '../atoms/pill_button.dart';
import '../atoms/rupi_rive_mascot.dart';

/// Bottom sheet ramah yang tampil saat fitur berlabel Rupopi Pro diakses
/// oleh akun Gratis (ketika `closedBetaUnlockAll == false`).
class ProFeatureGateSheet extends StatelessWidget {
  const ProFeatureGateSheet({super.key, required this.access});

  final RupopiFeatureAccess access;

  static Future<void> show(
    BuildContext context, {
    required RupopiFeatureAccess access,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SakuColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => ProFeatureGateSheet(access: access),
    );
  }

  @override
  Widget build(BuildContext context) {
    final feature = access.feature;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: SakuColors.border,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            const SizedBox(height: 18),
            const RupiInteractiveMascot(
              width: 88,
              height: 76,
              mood: RupiMood.celebrating,
              isStarry: true,
              interactive: false,
              enableSound: false,
              enableAutoBlink: false,
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: SakuColors.rupi.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(999),
              ),
              child: const Text(
                'RUPOPI PRO',
                style: TextStyle(
                  color: SakuColors.ink,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              feature.title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: SakuColors.ink,
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              access.upgradePitch ?? feature.subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: SakuColors.inkMuted,
                fontSize: 13.5,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: SakuColors.subtleSurface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: SakuColors.border),
              ),
              child: const Text(
                'Catatan: Fitur kebiasaan inti Rupopi (catat manual, saldo, budget, tabungan, & kartu bagikan progres) tetap gratis selamanya. Paket Rupopi Pro sedang disiapkan setelah fase Closed Beta.',
                style: TextStyle(
                  color: SakuColors.inkSecondary,
                  fontSize: 12,
                  height: 1.45,
                ),
              ),
            ),
            const SizedBox(height: 18),
            PillButton(
              label: 'Mengerti',
              expand: true,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}
