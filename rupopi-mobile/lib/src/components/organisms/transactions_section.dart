import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';

import '../../data/category_catalog.dart';
import '../../data/transaction_model.dart';
import '../../data/wallet_model.dart';
import '../atoms/index.dart';
import '../molecules/index.dart';
import 'transaction_detail_page.dart';

enum TxFilter { all, expense, income, transfer, savings, receipt }

/// Daftar transaksi: ringkas di Beranda, lengkap dengan pencarian, saringan,
/// dan jumlah harian di tab Riwayat.
class TransactionsSection extends StatefulWidget {
  const TransactionsSection({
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
  State<TransactionsSection> createState() => _TransactionsSectionState();
}

class _TransactionsSectionState extends State<TransactionsSection> {
  static const _pageSize = 150;
  int _visibleCount = _pageSize;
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
  void didUpdateWidget(covariant TransactionsSection oldWidget) {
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
    if (diff == 0) return 'Hari ini';
    if (diff == 1) return 'Kemarin';
    return SakuFormatters.shortDate(date);
  }

  void _openDetail(TransactionModel transaction) {
    TransactionDetailPage.open(
      context,
      transaction: transaction,
      walletsById: widget.walletsById,
      onDelete: widget.onDeleteTransaction,
    );
  }

  @override
  Widget build(BuildContext context) {
    final allFiltered = widget.compactHomeMode
        ? widget.transactions
        : _filtered;
    final hasMoreInCompact =
        widget.compactHomeMode && allFiltered.length > widget.maxPreviewItems;
    final items = hasMoreInCompact
        ? allFiltered.take(widget.maxPreviewItems).toList()
        : allFiltered;

    // Header tetap menghitung seluruh hari, termasuk baris di halaman berikut.
    final grouped = <String, List<TransactionModel>>{};
    final visibleByDay = <String, int>{};
    for (final (index, tx) in items.indexed) {
      final label = _dateGroupHeader(tx.occurredAt);
      grouped.putIfAbsent(label, () => []).add(tx);
      if (index < _visibleCount) {
        visibleByDay[label] = (visibleByDay[label] ?? 0) + 1;
      }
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
                      onTap: () => _openDetail(tx),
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
              ...visibleByDay.entries.map((entry) {
                final day = grouped[entry.key]!;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _DayHeader(label: entry.key, items: day),
                    ...List.generate(entry.value, (i) {
                      final tx = day[i];
                      final wallet = widget.walletsById[tx.walletId];
                      return Column(
                        children: [
                          TransactionRow(
                            transaction: tx,
                            wallet: wallet,
                            showDate: false,
                            showPlainType: false,
                            onTap: () => _openDetail(tx),
                          ),
                          if (i < entry.value - 1)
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
            if (!widget.compactHomeMode && items.length > _visibleCount)
              Center(
                child: TextButton(
                  onPressed: () => setState(() => _visibleCount += _pageSize),
                  child: const Text('Muat lebih banyak'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Tanggal di kiri, uang yang keluar dan masuk hari itu di kanan.
class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.label, required this.items});

  final String label;
  final List<TransactionModel> items;

  @override
  Widget build(BuildContext context) {
    final expense = items
        .where((t) => t.isNetOutflow)
        .fold(0.0, (sum, t) => sum + t.amount);
    final income = items
        .where((t) => t.type == TransactionType.income && !t.isEntrusted)
        .fold(0.0, (sum, t) => sum + t.amount);

    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 4),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final hasTotals = income > 0 || expense > 0;
          final maxTotalsWidth = constraints.hasBoundedWidth
              ? constraints.maxWidth * 0.65
              : 200.0;
          return Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: SakuColors.inkSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (hasTotals) const SizedBox(width: 8),
              if (hasTotals)
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxTotalsWidth),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (income > 0)
                          Text(
                            '+${SakuFormatters.rupiah(income)}',
                            style: _totalStyle.copyWith(
                              color: SakuColors.positive,
                            ),
                          ),
                        if (income > 0 && expense > 0)
                          const SizedBox(width: 10),
                        if (expense > 0)
                          Text(
                            '-${SakuFormatters.rupiah(expense)}',
                            style: _totalStyle,
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  static const _totalStyle = TextStyle(
    color: SakuColors.inkMuted,
    fontSize: 12.5,
    fontWeight: FontWeight.w600,
    fontFeatures: [FontFeature.tabularFigures()],
  );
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
              color: selected ? SakuColors.onRupi : SakuColors.inkMuted,
              fontSize: 12,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
