import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';

import '../../data/wallet_model.dart';
import 'form_fields.dart';
import 'saku_page.dart';

/// Halaman memilih dompet, dipakai di Beranda dan isian transaksi.
class WalletPickerPage extends StatelessWidget {
  const WalletPickerPage({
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

  static Future<void> open(
    BuildContext context, {
    required List<WalletModel> wallets,
    required String? selectedId,
    required ValueChanged<String?> onSelected,
    String title = 'Pilih Dompet',
    bool includeAllOption = false,
    bool includeExternalOption = false,
    String? excludeWalletId,
    double? totalAllBalance,
  }) => SakuPage.open<void>(
    context,
    (_) => WalletPickerPage(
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
    final computedAllTotal =
        totalAllBalance ??
        wallets
            .where((w) => w.isBalanceKnown)
            .fold<double>(0, (sum, w) => sum + w.balance);
    final isAllUnknown =
        wallets.isNotEmpty && wallets.every((w) => !w.isBalanceKnown);

    void choose(String? id) {
      HapticFeedback.selectionClick();
      Navigator.of(context).pop();
      onSelected(id);
    }

    return SakuPage(
      title: title,
      child: FormGroup(
        indent: 66,
        children: [
          if (includeAllOption)
            _WalletOptionRow(
              name: 'Semua Dompet',
              subtitle: isAllUnknown
                  ? WalletModel.unfilledLabel
                  : SakuFormatters.rupiah(computedAllTotal),
              accentColor: SakuColors.ink,
              icon: Icons.layers_outlined,
              isSelected: selectedId == null,
              onTap: () => choose(null),
            ),
          if (includeExternalOption)
            _WalletOptionRow(
              name: 'Orang Lain',
              subtitle: 'Kirim ke rekening / e-wallet lain',
              accentColor: SakuColors.cardBlue,
              icon: Icons.person_outline_rounded,
              isSelected: selectedId == externalRecipientId,
              onTap: () => choose(externalRecipientId),
            ),
          for (final wallet in visibleWallets)
            _WalletOptionRow(
              name: wallet.name,
              subtitle: wallet.isShared
                  ? 'Bersama, ${wallet.balanceLabel}'
                  : wallet.balanceLabel,
              accentColor: wallet.theme.accentColor,
              icon: wallet.isShared
                  ? Icons.groups_outlined
                  : _walletTypeIcon(wallet.type),
              isSelected: wallet.id == selectedId,
              isFrozen: wallet.isFrozen,
              onTap: () => choose(wallet.id),
            ),
        ],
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
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 19, color: SakuColors.ink),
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
                            fontSize: 15,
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
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            RadioMark(selected: isSelected),
          ],
        ),
      ),
    );
  }
}
