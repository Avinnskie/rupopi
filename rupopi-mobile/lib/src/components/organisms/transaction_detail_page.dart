import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/rupopi_assets.dart';

import '../../data/category_catalog.dart';
import '../../data/transaction_model.dart';
import '../../data/wallet_model.dart';
import '../atoms/index.dart';
import '../molecules/index.dart';
import '../providers/finance_provider.dart';

/// Rincian satu transaksi, termasuk daftar barang dari struk kalau ada.
class TransactionDetailPage extends StatelessWidget {
  const TransactionDetailPage({
    super.key,
    required this.transaction,
    required this.walletsById,
    required this.onDelete,
    this.recordedBy,
  });

  final TransactionModel transaction;
  final Map<String, WalletModel> walletsById;

  /// Kosong kalau catatannya punya orang lain, jadi hanya bisa dilihat.
  final ValueChanged<String>? onDelete;

  /// Nama pencatat, hanya untuk dompet bersama.
  final String? recordedBy;

  static Future<void> open(
    BuildContext context, {
    required TransactionModel transaction,
    required Map<String, WalletModel> walletsById,
    required ValueChanged<String>? onDelete,
    String? recordedBy,
  }) => SakuPage.open<void>(
    context,
    (_) => TransactionDetailPage(
      transaction: transaction,
      walletsById: walletsById,
      onDelete: onDelete,
      recordedBy: recordedBy,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final tx = transaction;
    final isTransfer = tx.type == TransactionType.transfer;
    final category = CategoryCatalog.byId(tx.categoryId);
    final wallet = walletsById[tx.walletId];
    final destination = walletsById[tx.destinationWalletId];
    final note = tx.note?.trim() ?? '';
    final merchant = tx.merchant?.trim() ?? '';
    final typeLabel = tx.isExternalTransfer
        ? 'Transfer ke Orang Lain'
        : isTransfer
        ? 'Transfer Antar Dompet'
        : tx.type.label;

    final onDelete = this.onDelete;
    return SakuPage(
      title: 'Detail Transaksi',
      footer: onDelete == null ? null : OutlinedButton.icon(
        onPressed: () async {
          final effect = context.read<FinanceProvider?>()?.effectOfDeleting(tx);
          final confirmed = await confirmDelete(
            context,
            title: 'Hapus transaksi ini?',
            message: [
              'Saldo dompetnya ikut dikembalikan seperti sebelum transaksi '
                  'ini dicatat.',
              ?effect,
            ].join(' '),
          );
          if (!confirmed || !context.mounted) return;
          Navigator.of(context).pop();
          onDelete(tx.id);
        },
        icon: const Icon(
          Icons.delete_outline_rounded,
          size: 18,
          color: SakuColors.danger,
        ),
        label: const Text(
          'Hapus Transaksi',
          style: TextStyle(color: SakuColors.danger, fontSize: 14),
        ),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(50),
          side: BorderSide(color: SakuColors.danger.withValues(alpha: 0.28)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageIntro(
            leading: CategoryAvatar(
              icon: isTransfer ? Icons.swap_horiz_rounded : category.icon,
              color: isTransfer ? SakuColors.cardBlue : category.color,
              assetPath: tx.isEntrusted
                  ? RupopiAssets.featTitipan
                  : isTransfer
                  ? RupopiAssets.featTransfer
                  : category.assetPath,
              size: 64,
            ),
            title: tx.title,
            subtitle: SakuFormatters.relativeDay(tx.occurredAt),
          ),
          const SizedBox(height: 16),
          Center(
            child: SignedCurrencyText(
              amount: tx.amount,
              isPositive: tx.type == TransactionType.income,
              fontSize: 36,
            ),
          ),
          if (tx.discountAmount > 0) ...[
            const SizedBox(height: 10),
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: SakuColors.pastelMint.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Hemat ${SakuFormatters.rupiah(tx.discountAmount)} dari voucher',
                  style: const TextStyle(
                    color: SakuColors.positive,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 26),
          FormGroup(
            indent: 16,
            children: [
              DetailRow(
                label: isTransfer ? 'Dari Dompet' : 'Dompet',
                value: wallet?.name ?? '-',
              ),
              if (destination != null)
                DetailRow(label: 'Ke Dompet', value: destination.name)
              else if (tx.isExternalTransfer)
                DetailRow(
                  label: 'Penerima',
                  value: merchant.isEmpty ? 'Orang Lain' : merchant,
                ),
              if (recordedBy != null)
                DetailRow(label: 'Dicatat oleh', value: recordedBy!),
              if (!isTransfer)
                DetailRow(label: 'Kategori', value: category.label),
              DetailRow(label: 'Tipe', value: typeLabel),
              if (note.isNotEmpty) DetailRow(label: 'Catatan', value: note),
            ],
          ),
          if (tx.receiptItems.isNotEmpty) ...[
            const SizedBox(height: 26),
            FieldLabel(
              'Isi struk',
              trailing: '${tx.receiptItems.length} barang',
            ),
            FormGroup(
              indent: 16,
              children: [
                for (final item in tx.receiptItems)
                  DetailRow(
                    label: '${item.quantity} x ${item.name}',
                    value: SakuFormatters.rupiah(item.price),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
