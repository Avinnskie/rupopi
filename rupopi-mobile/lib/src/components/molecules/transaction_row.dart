import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/rupopi_assets.dart';

import '../../data/category_catalog.dart';
import '../../data/transaction_model.dart';
import '../../data/wallet_model.dart';
import '../atoms/index.dart';

class TransactionRow extends StatelessWidget {
  const TransactionRow({
    super.key,
    required this.transaction,
    this.wallet,
    this.byline,
    this.bylineColor,
    this.onTap,
    this.compact = false,
    this.showDate = true,
    this.showPlainType = true,
  });

  final TransactionModel transaction;
  final WalletModel? wallet;

  /// Pengganti nama dompet, misalnya nama pencatat di dompet bersama.
  final String? byline;
  final Color? bylineColor;
  final VoidCallback? onTap;
  final bool compact;

  /// Matikan kalau tanggalnya sudah tertulis di judul kelompok.
  final bool showDate;

  /// Matikan untuk menyembunyikan "Pengeluaran" dan "Pemasukan", yang sudah
  /// terbaca dari tanda plus minusnya.
  final bool showPlainType;

  @override
  Widget build(BuildContext context) {
    final category = CategoryCatalog.byId(transaction.categoryId);
    final isPositive = transaction.type == TransactionType.income;
    final isSavings = transaction.type == TransactionType.savings;
    final isTransfer = transaction.type == TransactionType.transfer;

    final typeTag = transaction.isEntrusted
        ? 'Titipan'
        : transaction.isFromReceipt
            ? 'Scan OCR'
            : transaction.isExternalTransfer
                ? 'Ke Orang Lain'
                : isTransfer
                    ? 'Antar Dompet'
                    : isSavings
                        ? 'Tabungan'
                        : isPositive
                            ? 'Pemasukan'
                            : 'Pengeluaran';
    final isPlainType = typeTag == 'Pengeluaran' || typeTag == 'Pemasukan';
    final when = compact
        ? SakuFormatters.compactTimeOrDay(transaction.occurredAt)
        : showDate
            ? SakuFormatters.relativeDay(transaction.occurredAt)
            : SakuFormatters.clock(transaction.occurredAt);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
          child: Row(
            children: [
              CategoryAvatar(
                icon: isTransfer ? Icons.swap_horiz_rounded : category.icon,
                color: isTransfer ? SakuColors.cardBlue : category.color,
                assetPath: transaction.isEntrusted
                    ? RupopiAssets.featTitipan
                    : isTransfer
                        ? RupopiAssets.featTransfer
                        : category.assetPath,
                walletDotColor: bylineColor ?? wallet?.theme.accentColor,
                size: 46,
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      transaction.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: SakuColors.ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${byline ?? wallet?.name ?? category.label}, $when',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: SakuColors.inkMuted,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                flex: 0,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: SignedCurrencyText(
                        amount: transaction.amount,
                        isPositive: isPositive,
                        fontSize: 14.5,
                        neutralColor: isSavings
                            ? SakuColors.cardBlueDeep
                            : SakuColors.ink,
                      ),
                    ),
                    if (transaction.discountAmount > 0) ...[
                      const SizedBox(height: 2),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: SakuColors.pastelMint.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Hemat ${SakuFormatters.compactRupiah(transaction.discountAmount)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: SakuColors.positive,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ] else if (!compact &&
                        (showPlainType || !isPlainType)) ...[
                      const SizedBox(height: 2),
                      Text(
                        typeTag,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: transaction.isEntrusted
                              ? SakuColors.cardVioletDeep
                              : transaction.isFromReceipt
                                  ? SakuColors.cardBlueDeep
                                  : SakuColors.inkMuted,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
