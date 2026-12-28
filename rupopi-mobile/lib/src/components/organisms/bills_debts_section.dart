import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/bill_debt_model.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/rupopi_assets.dart';
import '../atoms/index.dart';
import '../molecules/index.dart';
import '../providers/finance_provider.dart';
import 'bill_debt_pages.dart';

class BillsDebtsSection extends StatefulWidget {
  const BillsDebtsSection({super.key});

  @override
  State<BillsDebtsSection> createState() => _BillsDebtsSectionState();
}

class _BillsDebtsSectionState extends State<BillsDebtsSection> {
  BillDebtKind? _filterKind;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    final allItems = provider.billsDebts;
    final items = _filterKind == null
        ? allItems
        : allItems.where((e) => e.kind == _filterKind).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Tagihan & Hutang/Piutang',
                style: TextStyle(
                  color: SakuColors.textOnLightPrimary,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            PillButton(
              label: 'Tambah',
              icon: Icons.add_rounded,
              variant: PillButtonVariant.darkSolid,
              compact: true,
              onPressed: () => BillDebtFormPage.open(context),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Compact summary strip
        Row(
          children: [
            Expanded(
              child: MetricPillCard(
                label: 'Tagihan',
                value: SakuFormatters.compactRupiah(provider.totalUnpaidBills),
                icon: Icons.receipt_long_rounded,
                accentColor: SakuColors.cardYellowDeep,
                assetPath: RupopiAssets.featTagihan,
                onDark: false,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: MetricPillCard(
                label: 'Hutang',
                value: SakuFormatters.compactRupiah(provider.totalUnpaidDebts),
                icon: Icons.call_made_rounded,
                accentColor: SakuColors.danger,
                assetPath: RupopiAssets.featTransfer,
                onDark: false,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: MetricPillCard(
                label: 'Piutang',
                value: SakuFormatters.compactRupiah(
                  provider.totalUnpaidReceivables,
                ),
                icon: Icons.call_received_rounded,
                accentColor: SakuColors.positive,
                assetPath: RupopiAssets.featIsiSaldo,
                onDark: false,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _KindChip(
                label: 'Semua',
                selected: _filterKind == null,
                onTap: () => setState(() => _filterKind = null),
              ),
              _KindChip(
                label: 'Tagihan Rutin',
                selected: _filterKind == BillDebtKind.bill,
                onTap: () => setState(() => _filterKind = BillDebtKind.bill),
              ),
              _KindChip(
                label: 'Hutang Saya',
                selected: _filterKind == BillDebtKind.debt,
                onTap: () => setState(() => _filterKind = BillDebtKind.debt),
              ),
              _KindChip(
                label: 'Piutang',
                selected: _filterKind == BillDebtKind.receivable,
                onTap: () =>
                    setState(() => _filterKind = BillDebtKind.receivable),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 12),
            child: Center(
              child: Column(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.asset(
                      RupopiAssets.featTagihan,
                      width: 54,
                      height: 54,
                      fit: BoxFit.cover,
                      filterQuality: FilterQuality.medium,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Belum ada tagihan atau hutang',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: SakuColors.ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Catat tagihan rutin bulanan, hutang, atau piutang agar tidak terlewat jatuh tempo.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: SakuColors.inkMuted,
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 14),
                  PillButton(
                    label: 'Tambah Catatan',
                    icon: Icons.add_rounded,
                    variant: PillButtonVariant.darkSolid,
                    compact: true,
                    onPressed: () => BillDebtFormPage.open(context),
                  ),
                ],
              ),
            ),
          )
        else
          ...items.map(
            (item) => BillDebtCard(
              item: item,
              onSettle: () => BillDebtSettlePage.open(context, item),
              onDelete: () => provider.deleteBillDebt(item.id),
            ),
          ),
      ],
    );
  }
}

class _KindChip extends StatelessWidget {
  const _KindChip({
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
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          decoration: BoxDecoration(
            color: selected
                ? SakuColors.textOnLightPrimary
                : SakuColors.lightSoftSurface,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : SakuColors.textOnLightMuted,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
