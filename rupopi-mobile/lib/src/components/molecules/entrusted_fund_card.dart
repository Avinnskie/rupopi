import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';

import '../../data/entrusted_fund_model.dart';
import '../atoms/index.dart';

class EntrustedFundCard extends StatelessWidget {
  const EntrustedFundCard({
    super.key,
    required this.fund,
    required this.walletName,
    required this.onRelease,
    required this.onDelete,
  });

  final EntrustedFundModel fund;
  final String walletName;
  final VoidCallback onRelease;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final isSettled = fund.isSettled;
    final badgeColor = isSettled ? SakuColors.positive : SakuColors.cardViolet;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: SakuColors.softSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isSettled
              ? SakuColors.positive.withValues(alpha: 0.25)
              : SakuColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CategoryAvatar(
                icon: fund.purpose.icon,
                color: badgeColor,
                assetPath: fund.purpose.assetPath,
                size: 40,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fund.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: SakuColors.ink,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Dari ${fund.ownerName} - $walletName',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: SakuColors.inkMuted,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(
                label: isSettled ? 'Selesai' : 'Titipan',
                color: badgeColor,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isSettled ? 'Total Dicairkan' : 'Sisa Dititipkan',
                      style: const TextStyle(
                        color: SakuColors.inkMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      SakuFormatters.rupiah(
                        isSettled ? fund.amount : fund.remainingAmount,
                      ),
                      style: const TextStyle(
                        color: SakuColors.ink,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              if (!isSettled)
                PillButton(
                  label: 'Cairkan',
                  icon: Icons.send_rounded,
                  variant: PillButtonVariant.darkSolid,
                  compact: true,
                  onPressed: onRelease,
                ),
              const SizedBox(width: 4),
              IconButton(
                onPressed: onDelete,
                tooltip: 'Hapus catatan titipan',
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 19,
                  color: SakuColors.inkMuted,
                ),
              ),
            ],
          ),
          if (!isSettled && fund.releasedAmount > 0) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: fund.releaseProgress,
                minHeight: 6,
                backgroundColor: SakuColors.surface,
                valueColor: const AlwaysStoppedAnimation<Color>(
                  SakuColors.cardVioletDeep,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Sudah diteruskan ${SakuFormatters.rupiah(fund.releasedAmount)} dari ${SakuFormatters.rupiah(fund.amount)}',
              style: const TextStyle(
                color: SakuColors.inkMuted,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (fund.note != null && fund.note!.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              fund.note!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: SakuColors.inkMuted,
                fontSize: 11.5,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
