import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';

import '../../data/wallet_model.dart';
import '../atoms/index.dart';

/// Clean, minimalist bottom-sheet wallet selector replacing cramped floating
/// popup menus across Beranda and transaction entry forms.
class WalletPickerSheet extends StatelessWidget {
  const WalletPickerSheet({
    super.key,
    required this.wallets,
    required this.selectedId,
    required this.onSelected,
    this.title = 'Pilih Dompet',
    this.includeAllOption = false,
    this.includeExternalOption = false,
    this.excludeWalletId,
    this.totalAllBalance,
  });

  /// Sentinel ID representing an external transfer recipient ("Orang Lain").
  static const String externalRecipientId = '__external_recipient__';

  final List<WalletModel> wallets;
  final String? selectedId;
  final ValueChanged<String?> onSelected;
  final String title;
  final bool includeAllOption;
  final bool includeExternalOption;
  final String? excludeWalletId;
  final double? totalAllBalance;

  static Future<void> show(
    BuildContext context, {
    required List<WalletModel> wallets,
    required String? selectedId,
    required ValueChanged<String?> onSelected,
    String title = 'Pilih Dompet',
    bool includeAllOption = false,
    bool includeExternalOption = false,
    String? excludeWalletId,
    double? totalAllBalance,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SakuColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => WalletPickerSheet(
        wallets: wallets,
        selectedId: selectedId,
        onSelected: onSelected,
        title: title,
        includeAllOption: includeAllOption,
        includeExternalOption: includeExternalOption,
        excludeWalletId: excludeWalletId,
        totalAllBalance: totalAllBalance,
      ),
    );
  }

  IconData _walletTypeIcon(WalletType type) {
    return switch (type) {
      WalletType.bank => Icons.account_balance_outlined,
      WalletType.ewallet => Icons.account_balance_wallet_outlined,
      WalletType.cash => Icons.payments_outlined,
    };
  }

  @override
  Widget build(BuildContext context) {
    final visibleWallets = excludeWalletId == null
        ? wallets
        : wallets.where((w) => w.id != excludeWalletId).toList();
    final computedAllTotal = totalAllBalance ??
        wallets.fold<double>(0, (sum, w) => sum + w.balance);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SheetHandle(),
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: SakuColors.ink,
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
                BouncyTap(
                  onTap: () => Navigator.of(context).pop(),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: const BoxDecoration(
                      color: SakuColors.softSurface,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.close_rounded,
                      size: 17,
                      color: SakuColors.inkSecondary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              decoration: BoxDecoration(
                color: SakuColors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: SakuColors.border),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (includeAllOption) ...[
                    _WalletOptionRow(
                      name: 'Semua Dompet',
                      subtitle: SakuFormatters.rupiah(computedAllTotal),
                      accentColor: SakuColors.ink,
                      icon: Icons.layers_outlined,
                      isSelected: selectedId == null,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        Navigator.of(context).pop();
                        onSelected(null);
                      },
                    ),
                    if (includeExternalOption || visibleWallets.isNotEmpty)
                      const Divider(
                        height: 1,
                        indent: 58,
                        endIndent: 14,
                        color: SakuColors.border,
                      ),
                  ],
                  if (includeExternalOption) ...[
                    _WalletOptionRow(
                      name: 'Orang Lain',
                      subtitle: 'Kirim ke rekening / e-wallet lain',
                      accentColor: SakuColors.cardBlue,
                      icon: Icons.person_outline_rounded,
                      isSelected: selectedId == externalRecipientId,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        Navigator.of(context).pop();
                        onSelected(externalRecipientId);
                      },
                    ),
                    if (visibleWallets.isNotEmpty)
                      const Divider(
                        height: 1,
                        indent: 58,
                        endIndent: 14,
                        color: SakuColors.border,
                      ),
                  ],
                  for (var i = 0; i < visibleWallets.length; i++) ...[
                    _WalletOptionRow(
                      name: visibleWallets[i].name,
                      subtitle: SakuFormatters.rupiah(visibleWallets[i].balance),
                      accentColor: visibleWallets[i].theme.accentColor,
                      icon: _walletTypeIcon(visibleWallets[i].type),
                      isSelected: visibleWallets[i].id == selectedId,
                      isFrozen: visibleWallets[i].isFrozen,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        Navigator.of(context).pop();
                        onSelected(visibleWallets[i].id);
                      },
                    ),
                    if (i < visibleWallets.length - 1)
                      const Divider(
                        height: 1,
                        indent: 58,
                        endIndent: 14,
                        color: SakuColors.border,
                      ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WalletOptionRow extends StatelessWidget {
  const _WalletOptionRow({
    required this.name,
    required this.subtitle,
    required this.accentColor,
    required this.icon,
    required this.isSelected,
    required this.onTap,
    this.isFrozen = false,
  });

  final String name;
  final String subtitle;
  final Color accentColor;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;
  final bool isFrozen;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(
                icon,
                size: 17,
                color: SakuColors.ink,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: SakuColors.ink,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (isFrozen) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: SakuColors.softSurface,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Text(
                            'Beku',
                            style: TextStyle(
                              color: SakuColors.inkMuted,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: SakuColors.inkMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: isSelected ? SakuColors.ink : Colors.transparent,
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected ? SakuColors.ink : SakuColors.border,
                  width: 1.6,
                ),
              ),
              child: isSelected
                  ? const Icon(
                      Icons.check_rounded,
                      size: 14,
                      color: SakuColors.lime,
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
