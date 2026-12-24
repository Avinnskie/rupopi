import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/bill_debt_model.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/rupopi_assets.dart';
import '../atoms/index.dart';
import '../molecules/index.dart';
import '../providers/finance_provider.dart';
import 'success_confirmation_overlay.dart';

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
              onPressed: () => _openAddForm(context),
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
                    onPressed: () => _openAddForm(context),
                  ),
                ],
              ),
            ),
          )
        else
          ...items.map(
            (item) => BillDebtCard(
              item: item,
              onSettle: () => _openSettleSheet(context, item),
              onDelete: () => provider.deleteBillDebt(item.id),
            ),
          ),
      ],
    );
  }

  void _openSettleSheet(BuildContext context, BillDebtModel item) {
    final provider = context.read<FinanceProvider>();
    final wallets = provider.wallets;
    if (wallets.isEmpty) return;

    final amountCtrl = TextEditingController(
      text: SakuFormatters.formatPlainNumber(item.remainingAmount),
    );
    var selectedWalletId = wallets.first.id;
    final isReceivable = item.kind == BillDebtKind.receivable;
    String? amountError;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SakuColors.lightSheet,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  14,
                  20,
                  20 + MediaQuery.of(ctx).viewInsets.bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SheetHandle(),
                    Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.asset(
                            item.kind == BillDebtKind.receivable
                                ? RupopiAssets.featIsiSaldo
                                : item.kind == BillDebtKind.debt
                                    ? RupopiAssets.featTransfer
                                    : RupopiAssets.featTagihan,
                            width: 38,
                            height: 38,
                            fit: BoxFit.cover,
                            filterQuality: FilterQuality.medium,
                          ),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isReceivable
                                    ? 'Terima Pembayaran Piutang'
                                    : 'Bayar ${item.title}',
                                style: const TextStyle(
                                  color: SakuColors.textOnLightPrimary,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${item.counterparty} - Sisa ${SakuFormatters.rupiah(item.remainingAmount)}',
                                style: const TextStyle(
                                  color: SakuColors.textOnLightMuted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    AppTextField(
                      controller: amountCtrl,
                      label: 'Nominal Pembayaran (bisa cicilan / lunas)',
                      hint: '500.000',
                      prefixIcon: Icons.payments_outlined,
                      isCurrency: true,
                      errorText: amountError,
                      onChanged: (_) {
                        if (amountError != null) {
                          setModalState(() => amountError = null);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    Text(
                      isReceivable ? 'Masuk ke Dompet' : 'Bayar dari Dompet',
                      style: const TextStyle(
                        color: SakuColors.textOnLightMuted,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: wallets.map((w) {
                        final isSel = w.id == selectedWalletId;
                        return GestureDetector(
                          onTap: () =>
                              setModalState(() => selectedWalletId = w.id),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: isSel
                                  ? SakuColors.textOnLightPrimary
                                  : SakuColors.lightSoftSurface,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              w.name,
                              style: TextStyle(
                                color: isSel
                                    ? Colors.white
                                    : SakuColors.textOnLightPrimary,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 18),
                    PillButton(
                      label: isReceivable
                          ? 'Konfirmasi Diterima'
                          : 'Konfirmasi Pembayaran',
                      icon: Icons.check_circle_rounded,
                      variant: PillButtonVariant.darkSolid,
                      expand: true,
                      onPressed: () async {
                        final amt =
                            SakuFormatters.parseRupiahInput(amountCtrl.text);
                        if (amt <= 0) {
                          setModalState(
                            () => amountError = 'Nominal pembayaran perlu diisi',
                          );
                          SakuToast.warning(
                            ctx,
                            title: 'Nominal pembayaran perlu diisi',
                            subtitle: 'Masukkan nominal lebih dari Rp 0.',
                          );
                          return;
                        }
                        await provider.settleBillDebt(
                          id: item.id,
                          walletId: selectedWalletId,
                          customAmount: amt,
                        );
                        if (!ctx.mounted) return;
                        Navigator.of(ctx).pop();
                        if (context.mounted) {
                          await SuccessConfirmationOverlay.show(
                            context,
                            amount: amt,
                            title: isReceivable
                                ? 'Piutang Diterima'
                                : 'Pembayaran Berhasil',
                            subtitle: '${item.title} - ${item.counterparty}',
                          );
                        }
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _openAddForm(BuildContext context) {
    var kind = BillDebtKind.bill;
    final titleCtrl = TextEditingController();
    final partyCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    var isRecurring = true;
    var dueDate = DateTime.now().add(const Duration(days: 7));
    String? titleError;
    String? amountError;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SakuColors.lightSheet,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  14,
                  20,
                  20 + MediaQuery.of(ctx).viewInsets.bottom,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SheetHandle(),
                      Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.asset(
                              RupopiAssets.featTagihan,
                              width: 38,
                              height: 38,
                              fit: BoxFit.cover,
                              filterQuality: FilterQuality.medium,
                            ),
                          ),
                          const SizedBox(width: 11),
                          const Expanded(
                            child: Text(
                              'Catat Tagihan / Hutang / Piutang',
                              style: TextStyle(
                                color: SakuColors.textOnLightPrimary,
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      SegmentedPill<BillDebtKind>(
                        selected: kind,
                        onChanged: (next) => setModalState(() {
                          kind = next;
                          isRecurring = next == BillDebtKind.bill;
                        }),
                        items: const [
                          (value: BillDebtKind.bill, label: 'Tagihan'),
                          (value: BillDebtKind.debt, label: 'Hutang'),
                          (value: BillDebtKind.receivable, label: 'Piutang'),
                        ],
                      ),
                      const SizedBox(height: 14),
                      AppTextField(
                        controller: titleCtrl,
                        label: 'Judul',
                        hint: 'Listrik PLN, Kos, Patungan Makan...',
                        prefixIcon: Icons.title_rounded,
                        errorText: titleError,
                        onChanged: (_) {
                          if (titleError != null) {
                            setModalState(() => titleError = null);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      AppTextField(
                        controller: partyCtrl,
                        label: kind == BillDebtKind.bill
                            ? 'Penyedia Layanan'
                            : 'Nama Orang / Pihak',
                        hint: kind == BillDebtKind.bill
                            ? 'PLN, IndiHome, Pemilik Kos'
                            : 'Budi, Raka, Dina',
                        prefixIcon: Icons.person_outline_rounded,
                      ),
                      const SizedBox(height: 12),
                      AppTextField(
                        controller: amountCtrl,
                        label: 'Nominal (Rp)',
                        hint: '450.000',
                        prefixIcon: Icons.payments_outlined,
                        isCurrency: true,
                        errorText: amountError,
                        onChanged: (_) {
                          if (amountError != null) {
                            setModalState(() => amountError = null);
                          }
                        },
                      ),
                      const SizedBox(height: 10),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(
                          Icons.event_rounded,
                          color: SakuColors.textOnLightPrimary,
                        ),
                        title: const Text(
                          'Tanggal Jatuh Tempo',
                          style: TextStyle(
                            color: SakuColors.textOnLightMuted,
                            fontSize: 12,
                          ),
                        ),
                        subtitle: Text(
                          SakuFormatters.shortDate(dueDate),
                          style: const TextStyle(
                            color: SakuColors.textOnLightPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        trailing: TextButton(
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: ctx,
                              initialDate: dueDate,
                              firstDate: DateTime.now()
                                  .subtract(const Duration(days: 30)),
                              lastDate: DateTime.now()
                                  .add(const Duration(days: 1095)),
                            );
                            if (picked != null) {
                              setModalState(() => dueDate = picked);
                            }
                          },
                          child: const Text('Pilih'),
                        ),
                      ),
                      if (kind == BillDebtKind.bill)
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                            'Tagihan rutin setiap bulan',
                            style: TextStyle(
                              color: SakuColors.textOnLightPrimary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          value: isRecurring,
                          onChanged: (v) =>
                              setModalState(() => isRecurring = v),
                        ),
                      const SizedBox(height: 14),
                      PillButton(
                        label: 'Simpan Catatan',
                        variant: PillButtonVariant.darkSolid,
                        expand: true,
                        onPressed: () async {
                          final amt =
                              SakuFormatters.parseRupiahInput(amountCtrl.text);
                          final missingTitle = titleCtrl.text.trim().isEmpty;
                          final missingAmt = amt <= 0;
                          if (missingTitle || missingAmt) {
                            setModalState(() {
                              titleError =
                                  missingTitle ? 'Judul perlu diisi' : null;
                              amountError =
                                  missingAmt ? 'Nominal perlu diisi' : null;
                            });
                            SakuToast.warning(
                              ctx,
                              title: missingTitle && missingAmt
                                  ? 'Lengkapi data terlebih dahulu'
                                  : missingTitle
                                      ? 'Judul perlu diisi'
                                      : 'Nominal perlu diisi',
                              subtitle: missingTitle && missingAmt
                                  ? 'Judul dan nominal wajib diisi sebelum menyimpan.'
                                  : missingTitle
                                      ? 'Tulis judul tagihan, hutang, atau piutang.'
                                      : 'Masukkan nominal lebih dari Rp 0.',
                            );
                            return;
                          }
                          final itemTitle = titleCtrl.text.trim();
                          await context.read<FinanceProvider>().addBillDebt(
                                kind: kind,
                                title: itemTitle,
                                counterparty: partyCtrl.text.trim().isEmpty
                                    ? '-'
                                    : partyCtrl.text.trim(),
                                amount: amt,
                                dueDate: dueDate,
                                isRecurring: isRecurring,
                              );
                          if (ctx.mounted) Navigator.of(ctx).pop();
                          if (context.mounted) {
                            SakuToast.show(
                              context,
                              title: '$itemTitle Tercatat',
                              subtitle: SakuFormatters.rupiah(amt),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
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
