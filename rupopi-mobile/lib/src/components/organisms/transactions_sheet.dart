import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/rupopi_assets.dart';

import '../../data/category_catalog.dart';
import '../../data/transaction_model.dart';
import '../../data/wallet_model.dart';
import '../atoms/index.dart';
import '../molecules/index.dart';

enum TxFilter { all, expense, income, transfer, savings, receipt }

/// Airy rounded white Transactions Card with quick Lime filter pills,
/// date-grouped sections ("HARI INI", "KEMARIN", ...), and zero bottom void.
class TransactionsSheet extends StatefulWidget {
  const TransactionsSheet({
    super.key,
    required this.transactions,
    required this.walletsById,
    required this.onDeleteTransaction,
    this.showSearchInitially = false,
    this.compactHomeMode = false,
    this.maxPreviewItems = 4,
    this.bottomPadding = 118,
    this.onViewAllTap,
  });

  final List<TransactionModel> transactions;
  final Map<String, WalletModel> walletsById;
  final ValueChanged<String> onDeleteTransaction;
  final bool showSearchInitially;
  final bool compactHomeMode;
  final int maxPreviewItems;
  final double bottomPadding;
  final VoidCallback? onViewAllTap;

  @override
  State<TransactionsSheet> createState() => _TransactionsSheetState();
}

class _TransactionsSheetState extends State<TransactionsSheet> {
  TxFilter _filter = TxFilter.all;
  late bool _showSearch;
  String _query = '';
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _showSearch = widget.showSearchInitially;
  }

  @override
  void didUpdateWidget(covariant TransactionsSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.showSearchInitially != oldWidget.showSearchInitially) {
      _showSearch = widget.showSearchInitially;
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<TransactionModel> get _filtered {
    return widget.transactions.where((tx) {
      final matchesFilter = switch (_filter) {
        TxFilter.all => true,
        TxFilter.expense => tx.type == TransactionType.expense,
        TxFilter.income => tx.type == TransactionType.income,
        TxFilter.transfer => tx.type == TransactionType.transfer,
        TxFilter.savings => tx.type == TransactionType.savings,
        TxFilter.receipt => tx.isFromReceipt,
      };
      if (!matchesFilter) return false;
      if (_query.trim().isEmpty) return true;
      final q = _query.toLowerCase();
      final cat = CategoryCatalog.byId(tx.categoryId).label.toLowerCase();
      return tx.title.toLowerCase().contains(q) ||
          (tx.merchant?.toLowerCase().contains(q) ?? false) ||
          (tx.note?.toLowerCase().contains(q) ?? false) ||
          cat.contains(q);
    }).toList();
  }

  String _dateGroupHeader(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    final diff = today.difference(target).inDays;
    if (diff == 0) return 'HARI INI';
    if (diff == 1) return 'KEMARIN';
    return SakuFormatters.shortDate(date).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final allFiltered = widget.compactHomeMode ? widget.transactions : _filtered;
    final hasMoreInCompact = widget.compactHomeMode &&
        allFiltered.length > widget.maxPreviewItems;
    final items = hasMoreInCompact
        ? allFiltered.take(widget.maxPreviewItems).toList()
        : allFiltered;

    // Group transactions by date header preserving chronological order
    final grouped = <String, List<TransactionModel>>{};
    for (final tx in items) {
      final label = _dateGroupHeader(tx.occurredAt);
      grouped.putIfAbsent(label, () => []).add(tx);
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, widget.bottomPadding),
      child: GlassSurface(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
        borderRadius: 26,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Transaksi',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: SakuColors.ink,
                      fontSize: 17.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (widget.compactHomeMode)
                  InkWell(
                    onTap: widget.onViewAllTap,
                    borderRadius: BorderRadius.circular(999),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Lihat semua',
                            style: TextStyle(
                              color: SakuColors.inkSecondary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          SizedBox(width: 2),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 16,
                            color: SakuColors.inkSecondary,
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        _showSearch = !_showSearch;
                        if (!_showSearch) {
                          _searchCtrl.clear();
                          _query = '';
                        }
                      });
                    },
                    child: Text(
                      _showSearch ? 'Tutup cari' : 'Cari',
                      style: const TextStyle(
                        color: SakuColors.inkMuted,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),

            if (!widget.compactHomeMode) ...[
              const SizedBox(height: 12),
              SizedBox(
                height: 36,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _FilterChip(
                      label: 'Semua',
                      selected: _filter == TxFilter.all,
                      onTap: () => setState(() => _filter = TxFilter.all),
                    ),
                    _FilterChip(
                      label: 'Pengeluaran',
                      selected: _filter == TxFilter.expense,
                      onTap: () => setState(() => _filter = TxFilter.expense),
                    ),
                    _FilterChip(
                      label: 'Pemasukan',
                      selected: _filter == TxFilter.income,
                      onTap: () => setState(() => _filter = TxFilter.income),
                    ),
                    _FilterChip(
                      label: 'Transfer',
                      selected: _filter == TxFilter.transfer,
                      onTap: () => setState(() => _filter = TxFilter.transfer),
                    ),
                    _FilterChip(
                      label: 'Tabungan',
                      selected: _filter == TxFilter.savings,
                      onTap: () => setState(() => _filter = TxFilter.savings),
                    ),
                    _FilterChip(
                      label: 'Scan OCR',
                      selected: _filter == TxFilter.receipt,
                      onTap: () => setState(() => _filter = TxFilter.receipt),
                    ),
                  ],
                ),
              ),
              if (_showSearch) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _query = v),
                  style: const TextStyle(
                    color: SakuColors.ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Cari toko, kategori, catatan...',
                    hintStyle: const TextStyle(color: SakuColors.inkMuted),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      size: 18,
                      color: SakuColors.inkMuted,
                    ),
                    filled: true,
                    fillColor: SakuColors.softSurface,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ],
            ],
            const SizedBox(height: 10),

            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 30),
                child: Center(
                  child: Column(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: SakuColors.softSurface,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(
                          Icons.receipt_long_outlined,
                          size: 26,
                          color: SakuColors.inkMuted,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Belum ada transaksi',
                        style: TextStyle(
                          color: SakuColors.ink,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      const Text(
                        'Ketuk Isi Saldo, Catat, atau Scan AI untuk mulai',
                        style: TextStyle(
                          color: SakuColors.inkMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else if (widget.compactHomeMode)
              ...List.generate(items.length, (i) {
                final tx = items[i];
                final wallet = widget.walletsById[tx.walletId];
                return Column(
                  children: [
                    TransactionRow(
                      transaction: tx,
                      wallet: wallet,
                      compact: true,
                      onTap: () => _openDetailSheet(context, tx, wallet),
                    ),
                    if (i < items.length - 1)
                      const Divider(
                        height: 1,
                        indent: 58,
                        color: SakuColors.softSurface,
                      ),
                  ],
                );
              })
            else
              ...grouped.entries.map((entry) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 10, bottom: 4),
                      child: Text(
                        entry.key,
                        style: const TextStyle(
                          color: SakuColors.inkMuted,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                    ...List.generate(entry.value.length, (i) {
                      final tx = entry.value[i];
                      final wallet = widget.walletsById[tx.walletId];
                      return Column(
                        children: [
                          TransactionRow(
                            transaction: tx,
                            wallet: wallet,
                            onTap: () => _openDetailSheet(context, tx, wallet),
                          ),
                          if (i < entry.value.length - 1)
                            const Divider(
                              height: 1,
                              indent: 58,
                              color: SakuColors.softSurface,
                            ),
                        ],
                      );
                    }),
                  ],
                );
              }),
          ],
        ),
      ),
    );
  }

  void _openDetailSheet(
    BuildContext context,
    TransactionModel tx,
    WalletModel? wallet,
  ) {
    final category = CategoryCatalog.byId(tx.categoryId);
    final destWallet = tx.destinationWalletId != null
        ? widget.walletsById[tx.destinationWalletId]
        : null;
    final isPositive = tx.type == TransactionType.income;
    final hasNote = tx.note != null && tx.note!.trim().isNotEmpty;
    final isExternalTransfer = tx.isExternalTransfer;
    final externalRecipient =
        (tx.merchant != null && tx.merchant!.trim().isNotEmpty)
            ? tx.merchant!.trim()
            : 'Orang Lain';
    final detailTypeLabel = isExternalTransfer
        ? 'Transfer ke Orang Lain'
        : tx.type == TransactionType.transfer
            ? 'Transfer Antar Dompet'
            : tx.type.label;
    final headerMeta = tx.type == TransactionType.transfer
        ? '$detailTypeLabel - ${SakuFormatters.relativeDay(tx.occurredAt)}'
        : '${category.label} - ${SakuFormatters.relativeDay(tx.occurredAt)}';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SakuColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        final maxSheetHeight = MediaQuery.sizeOf(ctx).height * 0.86;
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxSheetHeight),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 10),
                  child: SheetHandle(),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Centered Editorial Hero (Avatar + Title + Meta + Hero Amount)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(8, 2, 8, 16),
                          child: Column(
                            children: [
                              CategoryAvatar(
                                icon: tx.type == TransactionType.transfer
                                    ? Icons.swap_horiz_rounded
                                    : category.icon,
                                color: tx.type == TransactionType.transfer
                                    ? SakuColors.cardBlue
                                    : category.color,
                                assetPath: tx.isEntrusted
                                    ? RupopiAssets.featTitipan
                                    : tx.type == TransactionType.transfer
                                        ? RupopiAssets.featTransfer
                                        : category.assetPath,
                                size: 48,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                tx.title,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: SakuColors.ink,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                headerMeta,
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: SakuColors.inkMuted,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 12),
                              SignedCurrencyText(
                                amount: tx.amount,
                                isPositive: isPositive,
                                fontSize: 30,
                              ),
                              if (tx.discountAmount > 0) ...[
                                const SizedBox(height: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: SakuColors.pastelMint.withValues(
                                      alpha: 0.7,
                                    ),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    'Hemat ${SakuFormatters.rupiah(tx.discountAmount)} dari voucher',
                                    style: const TextStyle(
                                      color: SakuColors.positive,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),

                        // Clean Hairline Grouped Metadata Card (flush-right values)
                        Container(
                          decoration: BoxDecoration(
                            color: SakuColors.surface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: SakuColors.border),
                          ),
                          child: Column(
                            children: [
                              _DetailLine(
                                label: tx.type == TransactionType.transfer
                                    ? 'Dari Dompet'
                                    : 'Dompet',
                                value: wallet?.name ?? '-',
                              ),
                              if (destWallet != null) ...[
                                const Divider(
                                  height: 1,
                                  indent: 16,
                                  endIndent: 16,
                                  color: SakuColors.border,
                                ),
                                _DetailLine(
                                  label: 'Ke Dompet',
                                  value: destWallet.name,
                                ),
                              ] else if (isExternalTransfer) ...[
                                const Divider(
                                  height: 1,
                                  indent: 16,
                                  endIndent: 16,
                                  color: SakuColors.border,
                                ),
                                _DetailLine(
                                  label: 'Penerima',
                                  value: externalRecipient,
                                ),
                              ],
                              const Divider(
                                height: 1,
                                indent: 16,
                                endIndent: 16,
                                color: SakuColors.border,
                              ),
                              _DetailLine(
                                label: 'Tipe',
                                value: detailTypeLabel,
                              ),
                              if (hasNote) ...[
                                const Divider(
                                  height: 1,
                                  indent: 16,
                                  endIndent: 16,
                                  color: SakuColors.border,
                                ),
                                _DetailLine(
                                  label: 'Catatan',
                                  value: tx.note!.trim(),
                                ),
                              ],
                            ],
                          ),
                        ),

                        // Clean Hairline Grouped Receipt Items Card
                        if (tx.receiptItems.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Text(
                            'RINCIAN ITEM (${tx.receiptItems.length})',
                            style: const TextStyle(
                              color: SakuColors.inkMuted,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.0,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            decoration: BoxDecoration(
                              color: SakuColors.surface,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: SakuColors.border),
                            ),
                            child: Column(
                              children: [
                                for (var i = 0;
                                    i < tx.receiptItems.length;
                                    i++) ...[
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 15,
                                      vertical: 11,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            '${tx.receiptItems[i].quantity}× ${tx.receiptItems[i].name}',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: SakuColors.ink,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Text(
                                          SakuFormatters.rupiah(
                                            tx.receiptItems[i].price,
                                          ),
                                          style: const TextStyle(
                                            color: SakuColors.ink,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            fontFeatures: [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (i < tx.receiptItems.length - 1)
                                    const Divider(
                                      height: 1,
                                      indent: 15,
                                      endIndent: 15,
                                      color: SakuColors.border,
                                    ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                // Sticky Calm, Balanced Minimalist Footer
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
                  decoration: const BoxDecoration(
                    color: SakuColors.surface,
                    border: Border(top: BorderSide(color: SakuColors.border)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 1,
                        child: SizedBox(
                          height: 48,
                          child: OutlinedButton.icon(
                            onPressed: () {
                              Navigator.of(ctx).pop();
                              widget.onDeleteTransaction(tx.id);
                            },
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 16,
                              color: SakuColors.danger,
                            ),
                            label: const Text(
                              'Hapus',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: SakuColors.danger,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                              side: BorderSide(
                                color:
                                    SakuColors.danger.withValues(alpha: 0.28),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: SizedBox(
                          height: 48,
                          child: ElevatedButton(
                            onPressed: () => Navigator.of(ctx).pop(),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: SakuColors.ink,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                            child: const Text(
                              'Tutup',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? SakuColors.lime : SakuColors.softSurface,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? SakuColors.ink : SakuColors.inkMuted,
              fontSize: 12,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: SakuColors.inkMuted,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: SakuColors.ink,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
