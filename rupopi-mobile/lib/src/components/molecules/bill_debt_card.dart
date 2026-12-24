import 'package:flutter/material.dart';

import '../../data/bill_debt_model.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/rupopi_assets.dart';
import '../atoms/index.dart';

class BillDebtCard extends StatelessWidget {
  const BillDebtCard({
    super.key,
    required this.item,
    required this.onSettle,
    this.onDelete,
  });

  final BillDebtModel item;
  final VoidCallback onSettle;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final isPaid = item.status == SettlementStatus.paid;
    final days = item.daysUntilDue;

    final (icon, accent, assetPath) = switch (item.kind) {
      BillDebtKind.bill => (
          Icons.receipt_long_rounded,
          SakuColors.cardYellowDeep,
          RupopiAssets.featTagihan,
        ),
      BillDebtKind.debt => (
          Icons.call_made_rounded,
          SakuColors.danger,
          RupopiAssets.featTransfer,
        ),
      BillDebtKind.receivable => (
          Icons.call_received_rounded,
          SakuColors.positive,
          RupopiAssets.featIsiSaldo,
        ),
    };

    final dueLabel = isPaid
        ? 'Lunas'
        : days < 0
            ? 'Terlambat ${days.abs()} hari'
            : days == 0
                ? 'Jatuh tempo hari ini'
                : 'H-$days (${SakuFormatters.shortDate(item.dueDate)})';

    final dueColor = isPaid
        ? SakuColors.positive
        : days <= 1
            ? SakuColors.danger
            : days <= 5
                ? SakuColors.warning
                : SakuColors.textOnLightMuted;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: SakuColors.lightSoftSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: SakuColors.lightBorder, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CategoryAvatar(
                icon: icon,
                color: accent,
                assetPath: assetPath,
                size: 40,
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
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: SakuColors.textOnLightPrimary,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (item.isRecurring) ...[
                          const SizedBox(width: 6),
                          const Icon(
                            Icons.autorenew_rounded,
                            size: 14,
                            color: SakuColors.cardBlueDeep,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${item.kind.label} - ${item.counterparty}',
                      style: const TextStyle(
                        color: SakuColors.textOnLightMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              StatusBadge(label: dueLabel, color: dueColor, filled: isPaid),
              if (onDelete != null)
                IconButton(
                  onPressed: onDelete,
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    size: 18,
                    color: SakuColors.textOnLightMuted,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          if (item.paidAmount > 0 && !isPaid) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: (item.paidAmount / item.amount).clamp(0.0, 1.0),
                minHeight: 6,
                backgroundColor: SakuColors.lightBorder,
                valueColor: AlwaysStoppedAnimation<Color>(accent),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      SakuFormatters.rupiah(
                        isPaid ? item.amount : item.remainingAmount,
                      ),
                      style: const TextStyle(
                        color: SakuColors.textOnLightPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (item.paidAmount > 0 && !isPaid)
                      Text(
                        'Terbayar ${SakuFormatters.rupiah(item.paidAmount)} dari ${SakuFormatters.rupiah(item.amount)}',
                        style: const TextStyle(
                          color: SakuColors.textOnLightMuted,
                          fontSize: 11,
                        ),
                      ),
                  ],
                ),
              ),
              if (!isPaid)
                PillButton(
                  label: item.kind == BillDebtKind.receivable
                      ? 'Terima'
                      : 'Bayar',
                  icon: Icons.check_rounded,
                  variant: PillButtonVariant.darkSolid,
                  compact: true,
                  onPressed: onSettle,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
