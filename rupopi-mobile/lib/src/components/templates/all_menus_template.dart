import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/rupopi_assets.dart';

import '../atoms/index.dart';
import '../molecules/index.dart';

class AllMenuItem {
  const AllMenuItem({
    required this.label,
    this.assetPath,
    required this.fallbackIcon,
    required this.onTap,
    this.highlighted = false,
  });

  final String label;
  final String? assetPath;
  final IconData fallbackIcon;
  final VoidCallback onTap;
  final bool highlighted;
}

class AllMenuSection {
  const AllMenuSection({
    required this.title,
    required this.items,
  });

  final String title;
  final List<AllMenuItem> items;
}

/// Full-screen 08B / Semua Menu showcase organizing all 18 Rupopi Feature IP
/// icons into Transaksi, Perencanaan, and Ringkasan & akun.
class AllMenusTemplate extends StatelessWidget {
  const AllMenusTemplate({
    super.key,
    required this.sections,
  });

  final List<AllMenuSection> sections;

  @override
  Widget build(BuildContext context) {
    return SakuPage(
      title: 'Semua Menu',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, section) in sections.indexed) ...[
            if (i > 0) const SizedBox(height: 32),
            Text(
              section.title,
              style: const TextStyle(
                color: SakuColors.ink,
                fontSize: 16,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.25,
              ),
            ),
            const SizedBox(height: 16),
            _MenuGrid4Col(items: section.items),
          ],
        ],
      ),
    );
  }
}

class _MenuGrid4Col extends StatelessWidget {
  const _MenuGrid4Col({required this.items});

  final List<AllMenuItem> items;

  @override
  Widget build(BuildContext context) {
    final rows = <List<AllMenuItem>>[];
    for (var i = 0; i < items.length; i += 4) {
      rows.add(items.sublist(i, (i + 4).clamp(0, items.length)));
    }

    return Column(
      children: [
        for (var r = 0; r < rows.length; r++) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var c = 0; c < 4; c++)
                Expanded(
                  child: c < rows[r].length
                      ? Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: CircleActionButton(
                            icon: rows[r][c].fallbackIcon,
                            assetPath: rows[r][c].assetPath,
                            label: rows[r][c].label,
                            highlighted: rows[r][c].highlighted,
                            squircle: rows[r][c].assetPath == null,
                            size: 56,
                            onTap: rows[r][c].onTap,
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
            ],
          ),
          if (r < rows.length - 1) const SizedBox(height: 18),
        ],
      ],
    );
  }
}

/// Convenience helper mapping all 18 Figma Feature IP icons for quick reuse.
class AllMenusFactory {
  AllMenusFactory._();

  static List<AllMenuSection> buildSections({
    required VoidCallback onIsiSaldo,
    required VoidCallback onCatat,
    required VoidCallback onTransfer,
    required VoidCallback? onPindaiStruk,
    VoidCallback? onCatatSuara,
    VoidCallback? onSplitBill,
    VoidCallback? onAutoCaptureNotif,
    required VoidCallback onTabungan,
    required VoidCallback onNabung,
    required VoidCallback onCobaDulu,
    required VoidCallback onSusunUlang,
    required VoidCallback onTargetBaru,
    required VoidCallback onSisaAman,
    required VoidCallback onBudget,
    required VoidCallback onTagihan,
    required VoidCallback onTitipan,
    required VoidCallback? onPengingat,
    required VoidCallback onDompet,
    required VoidCallback onRiwayat,
    required VoidCallback onInsight,
    required VoidCallback onProfil,
  }) {
    return [
      AllMenuSection(
        title: 'Transaksi',
        items: [
          AllMenuItem(
            label: 'Isi Saldo',
            assetPath: RupopiAssets.featIsiSaldo,
            fallbackIcon: Icons.add_rounded,
            onTap: onIsiSaldo,
          ),
          AllMenuItem(
            label: 'Catat',
            assetPath: RupopiAssets.featCatat,
            fallbackIcon: Icons.receipt_long_rounded,
            onTap: onCatat,
          ),
          AllMenuItem(
            label: 'Transfer',
            assetPath: RupopiAssets.featTransfer,
            fallbackIcon: Icons.swap_horiz_rounded,
            onTap: onTransfer,
          ),
          if (onPindaiStruk != null)
            AllMenuItem(
              label: 'Pindai struk',
              assetPath: RupopiAssets.featPindaiStruk,
              fallbackIcon: Icons.document_scanner_rounded,
              onTap: onPindaiStruk,
            ),
          if (onCatatSuara != null)
            AllMenuItem(
              label: 'Catat suara',
              fallbackIcon: Icons.mic_rounded,
              highlighted: true,
              onTap: onCatatSuara,
            ),
          if (onSplitBill != null)
            AllMenuItem(
              label: 'Split Bill',
              fallbackIcon: Icons.call_split_rounded,
              onTap: onSplitBill,
            ),
          if (onAutoCaptureNotif != null)
            AllMenuItem(
              label: 'Auto-Catat',
              fallbackIcon: Icons.notifications_active_outlined,
              onTap: onAutoCaptureNotif,
            ),
        ],
      ),
      AllMenuSection(
        title: 'Perencanaan',
        items: [
          AllMenuItem(
            label: 'Tabungan',
            assetPath: RupopiAssets.featTabungan,
            fallbackIcon: Icons.savings_outlined,
            onTap: onTabungan,
          ),
          AllMenuItem(
            label: 'Nabung',
            assetPath: RupopiAssets.featNabung,
            fallbackIcon: Icons.savings_rounded,
            onTap: onNabung,
          ),
          AllMenuItem(
            label: 'Coba Dulu',
            assetPath: RupopiAssets.featCobaDulu,
            fallbackIcon: Icons.science_outlined,
            onTap: onCobaDulu,
          ),
          AllMenuItem(
            label: 'Susun Ulang',
            assetPath: RupopiAssets.featSusunUlang,
            fallbackIcon: Icons.tune_rounded,
            onTap: onSusunUlang,
          ),
          AllMenuItem(
            label: 'Target baru',
            assetPath: RupopiAssets.featTargetBaru,
            fallbackIcon: Icons.auto_awesome_rounded,
            onTap: onTargetBaru,
          ),
          AllMenuItem(
            label: 'Sisa Aman',
            assetPath: RupopiAssets.featSisaAman,
            fallbackIcon: Icons.shield_outlined,
            onTap: onSisaAman,
          ),
          AllMenuItem(
            label: 'Budget',
            assetPath: RupopiAssets.featBudget,
            fallbackIcon: Icons.pie_chart_outline_rounded,
            onTap: onBudget,
          ),
          AllMenuItem(
            label: 'Tagihan',
            assetPath: RupopiAssets.featTagihan,
            fallbackIcon: Icons.calendar_month_rounded,
            onTap: onTagihan,
          ),
          AllMenuItem(
            label: 'Titipan',
            assetPath: RupopiAssets.featTitipan,
            fallbackIcon: Icons.handshake_outlined,
            onTap: onTitipan,
          ),
          if (onPengingat != null)
            AllMenuItem(
              label: 'Pengingat',
              assetPath: RupopiAssets.featPengingat,
              fallbackIcon: Icons.notifications_none_rounded,
              onTap: onPengingat,
            ),
        ],
      ),
      AllMenuSection(
        title: 'Ringkasan & akun',
        items: [
          AllMenuItem(
            label: 'Dompet',
            assetPath: RupopiAssets.featDompet,
            fallbackIcon: Icons.account_balance_wallet_outlined,
            onTap: onDompet,
          ),
          AllMenuItem(
            label: 'Riwayat',
            assetPath: RupopiAssets.featRiwayat,
            fallbackIcon: Icons.history_rounded,
            onTap: onRiwayat,
          ),
          AllMenuItem(
            label: 'Insight',
            assetPath: RupopiAssets.featInsight,
            fallbackIcon: Icons.insights_rounded,
            onTap: onInsight,
          ),
          AllMenuItem(
            label: 'Profil',
            assetPath: RupopiAssets.featProfil,
            fallbackIcon: Icons.person_outline_rounded,
            onTap: onProfil,
          ),
        ],
      ),
    ];
  }
}
