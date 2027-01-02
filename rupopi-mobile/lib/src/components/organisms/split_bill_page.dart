import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/data/split_bill_model.dart';
import 'package:sakuflow/src/data/transaction_model.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/feature_environment.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/split_bill_engine.dart';

import '../atoms/index.dart';
import '../molecules/index.dart';
import '../providers/auth_provider.dart';
import '../providers/feature_flag_provider.dart';
import '../providers/finance_provider.dart';
import '../providers/split_bill_provider.dart';

/// Halaman Split Bill (Patungan): mendukung bagi rata (Gratis) dan per menu/
/// item lengkap pajak, service, serta diskon proporsional (tergerbang feature
/// flag `splitBillItemizedOcr`), pelacakan pelunasan, dan ekspor ringkasan WA.
class SplitBillPage extends StatefulWidget {
  const SplitBillPage({super.key});

  static Future<void> open(BuildContext context) =>
      SakuPage.open<void>(context, (_) => const SplitBillPage());

  @override
  State<SplitBillPage> createState() => _SplitBillPageState();
}

class _SplitBillPageState extends State<SplitBillPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final split = context.read<SplitBillProvider>();
      if (split.bills.isEmpty && !split.isLoading) {
        split.initialize();
      }
    });
  }

  Future<void> _openCreateSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SakuColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => const _CreateSplitBillSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final split = context.watch<SplitBillProvider>();
    final receivable = split.totalReceivableFor('me');

    return SakuPage(
      title: 'Split Bill',
      footer: PillButton(
        label: 'Buat Patungan Baru',
        expand: true,
        onPressed: () => _openCreateSheet(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: SakuColors.subtleSurface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: SakuColors.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Belum dikembalikan teman',
                        style: TextStyle(
                          color: SakuColors.inkMuted,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        SakuFormatters.rupiah(receivable),
                        style: const TextStyle(
                          color: SakuColors.ink,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.6,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${split.openBills.length} patungan aktif · ${split.settledBills.length} lunas',
                        style: const TextStyle(
                          color: SakuColors.inkMuted,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const RupiInteractiveMascot(
                  width: 68,
                  height: 60,
                  mood: RupiMood.happy,
                  interactive: false,
                  enableSound: false,
                  enableAutoBlink: false,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          if (split.isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else if (split.bills.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: SakuColors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: SakuColors.border),
              ),
              child: const Column(
                children: [
                  Text(
                    'Belum ada patungan tercatat',
                    style: TextStyle(
                      color: SakuColors.ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Hitung bagi rata atau per menu lengkap pajak & service tanpa selisih Rp 1, lalu pantau siapa yang sudah transfer.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: SakuColors.inkMuted,
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            )
          else ...[
            for (final bill in split.bills) ...[
              _SplitBillCard(
                bill: bill,
                onToggleSettled: (participantId, next) => split
                    .markParticipantSettled(
                      bill.id,
                      participantId,
                      isSettled: next,
                    ),
                onCopySummary: () async {
                  final text = SplitBillEngine.formatShareSummary(
                    bill,
                    SplitBillEngine.calculate(bill),
                  );
                  await Clipboard.setData(ClipboardData(text: text));
                  if (!context.mounted) return;
                  SakuToast.show(
                    context,
                    title: 'Ringkasan patungan disalin',
                    subtitle: 'Siap ditempel ke WhatsApp grup temanmu',
                  );
                },
                onDelete: () => split.deleteBill(bill.id),
              ),
              const SizedBox(height: 12),
            ],
          ],
        ],
      ),
    );
  }
}

class _SplitBillCard extends StatelessWidget {
  const _SplitBillCard({
    required this.bill,
    required this.onToggleSettled,
    required this.onCopySummary,
    required this.onDelete,
  });

  final SplitBillModel bill;
  final void Function(String participantId, bool next) onToggleSettled;
  final VoidCallback onCopySummary;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final breakdown = SplitBillEngine.calculate(bill);
    final settled = bill.isFullySettled;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: SakuColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: SakuColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      bill.title,
                      style: const TextStyle(
                        color: SakuColors.ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${bill.method.label} · ${bill.participants.length} orang',
                      style: const TextStyle(
                        color: SakuColors.inkMuted,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: settled
                      ? const Color(0xFFE5F6ED)
                      : const Color(0xFFFFF3CC),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  settled ? 'Lunas' : 'Aktif',
                  style: TextStyle(
                    color: settled
                        ? const Color(0xFF157347)
                        : const Color(0xFF8A5A00),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Total ${SakuFormatters.rupiah(breakdown.grandTotal)}',
            style: const TextStyle(
              color: SakuColors.ink,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          for (final share in breakdown.shares) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      share.participantName,
                      style: const TextStyle(
                        color: SakuColors.ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  Text(
                    SakuFormatters.rupiah(share.netShare),
                    style: const TextStyle(
                      color: SakuColors.ink,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (share.participantId != bill.payerId)
                    BouncyTap(
                      scaleDown: 0.94,
                      onTap: () => onToggleSettled(
                        share.participantId,
                        !share.isSettled,
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: share.isSettled
                              ? const Color(0xFFE5F6ED)
                              : SakuColors.softSurface,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: share.isSettled
                                ? const Color(0xFFB5E6CA)
                                : SakuColors.border,
                          ),
                        ),
                        child: Text(
                          share.isSettled ? 'Sudah bayar' : 'Tandai lunas',
                          style: TextStyle(
                            color: share.isSettled
                                ? const Color(0xFF157347)
                                : SakuColors.inkSecondary,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    )
                  else
                    const Text(
                      'Talangin',
                      style: TextStyle(
                        color: SakuColors.inkMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: PillButton(
                  label: 'Salin Rincian WA',
                  variant: PillButtonVariant.light,
                  expand: true,
                  onPressed: onCopySummary,
                ),
              ),
              const SizedBox(width: 8),
              RoundIconButton(
                icon: Icons.delete_outline_rounded,
                label: 'Hapus patungan',
                onTap: onDelete,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CreateSplitBillSheet extends StatefulWidget {
  const _CreateSplitBillSheet();

  @override
  State<_CreateSplitBillSheet> createState() => _CreateSplitBillSheetState();
}

class _CreateSplitBillSheetState extends State<_CreateSplitBillSheet> {
  final _titleCtrl = TextEditingController(text: 'Makan Bareng');
  final _amountCtrl = TextEditingController(text: '150000');
  final _taxCtrl = TextEditingController(text: '0');
  final _friendCtrl = TextEditingController();
  final _itemNameCtrl = TextEditingController();
  final _itemPriceCtrl = TextEditingController();

  SplitBillMethod _method = SplitBillMethod.equal;
  bool _recordMyShare = true;
  final List<SplitBillParticipant> _participants = [
    const SplitBillParticipant(
      id: 'me',
      name: 'Kamu',
      isPayer: true,
      isSettled: true,
    ),
    const SplitBillParticipant(id: 'f1', name: 'Teman 1'),
  ];
  final List<SplitBillItem> _items = [];

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    _taxCtrl.dispose();
    _friendCtrl.dispose();
    _itemNameCtrl.dispose();
    _itemPriceCtrl.dispose();
    super.dispose();
  }

  double _parseNum(String raw) =>
      double.tryParse(raw.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

  SplitBillModel _buildPreviewBill() {
    final now = DateTime.now();
    final tax = _parseNum(_taxCtrl.text);
    final subtotal = _method == SplitBillMethod.byItem && _items.isNotEmpty
        ? _items.fold<double>(0, (s, i) => s + i.lineTotal)
        : _parseNum(_amountCtrl.text);
    final total = subtotal + tax;
    final parts = [
      for (final p in _participants)
        p.id == 'me' ? p.copyWith(paidAmount: total, isPayer: true) : p,
    ];
    return SplitBillModel(
      id: 'sb_${now.microsecondsSinceEpoch}',
      title: _titleCtrl.text.trim().isEmpty
          ? 'Patungan'
          : _titleCtrl.text.trim(),
      payerId: 'me',
      method: _method,
      status: SplitBillStatus.open,
      subtotal: subtotal,
      taxAmount: tax,
      totalAmount: total,
      participants: parts,
      items: _items,
      occurredAt: now,
      createdAt: now,
      updatedAt: now,
    );
  }

  void _addFriend() {
    final name = _friendCtrl.text.trim();
    if (name.isEmpty) return;
    setState(() {
      _participants.add(
        SplitBillParticipant(
          id: 'f_${DateTime.now().microsecondsSinceEpoch}',
          name: name,
        ),
      );
      _friendCtrl.clear();
    });
  }

  void _addItem() {
    final name = _itemNameCtrl.text.trim();
    final price = _parseNum(_itemPriceCtrl.text);
    if (name.isEmpty || price <= 0) return;
    setState(() {
      _items.add(
        SplitBillItem(
          id: 'it_${DateTime.now().microsecondsSinceEpoch}',
          name: name,
          unitPrice: price,
          assignedParticipantIds: [for (final p in _participants) p.id],
        ),
      );
      _itemNameCtrl.clear();
      _itemPriceCtrl.clear();
    });
  }

  Future<void> _save() async {
    final bill = _buildPreviewBill();
    if (bill.totalAmount <= 0 || bill.participants.length < 2) {
      SakuToast.warning(
        context,
        title: 'Lengkapi nominal & minimal 2 peserta',
      );
      return;
    }
    final split = context.read<SplitBillProvider>();
    final finance = context.read<FinanceProvider>();
    await split.saveBill(bill);

    if (_recordMyShare) {
      final breakdown = SplitBillEngine.calculate(bill);
      final myShare = breakdown.shares
          .where((s) => s.participantId == 'me')
          .firstOrNull;
      final wallet =
          finance.activeWallets.where((w) => !w.isFrozen).firstOrNull ??
          finance.wallets.firstOrNull;
      if (myShare != null && myShare.netShare > 0 && wallet != null) {
        await finance.addTransaction(
          walletId: wallet.id,
          title: '${bill.title} (Porsi Split Bill)',
          categoryId: 'food',
          type: TransactionType.expense,
          amount: myShare.netShare,
          note: 'Split bill bersama ${bill.participants.length} orang',
        );
      }
    }

    if (!mounted) return;
    Navigator.of(context).pop();
    SakuToast.show(
      context,
      title: 'Patungan tersimpan',
      subtitle: 'Porsi tiap teman sudah dihitung presisi tanpa selisih Rp 1',
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final flags = context.watch<FeatureFlagProvider?>();
    final itemAccess = (flags != null)
        ? flags.access(
            RupopiFeature.splitBillItemizedOcr,
            accountTier: auth.planTier,
          )
        : RupopiFeatureEnvironment.current.evaluate(
            RupopiFeature.splitBillItemizedOcr,
            tier: auth.planTier,
          );
    final breakdown = SplitBillEngine.calculate(_buildPreviewBill());

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: SakuColors.border,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Buat Patungan Baru',
                style: TextStyle(
                  color: SakuColors.ink,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _ModeBtn(
                      label: 'Bagi Rata',
                      selected: _method == SplitBillMethod.equal,
                      onTap: () =>
                          setState(() => _method = SplitBillMethod.equal),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ModeBtn(
                      label: itemAccess.isAllowed
                          ? 'Per Menu / Item'
                          : 'Per Menu (Pro)',
                      selected: _method == SplitBillMethod.byItem,
                      onTap: () {
                        if (!itemAccess.isAllowed) {
                          ProFeatureGateSheet.show(context, access: itemAccess);
                          return;
                        }
                        setState(() => _method = SplitBillMethod.byItem);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _titleCtrl,
                decoration: const InputDecoration(labelText: 'Nama patungan'),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 10),
              if (_method == SplitBillMethod.equal)
                TextField(
                  controller: _amountCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Total tagihan (Rp)',
                  ),
                  onChanged: (_) => setState(() {}),
                )
              else ...[
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _itemNameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Nama menu',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _itemPriceCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Harga'),
                      ),
                    ),
                    IconButton(
                      onPressed: _addItem,
                      icon: const Icon(Icons.add_circle_rounded),
                    ),
                  ],
                ),
                if (_items.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  for (final (idx, item) in _items.indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${item.name} · ${SakuFormatters.rupiah(item.lineTotal)}',
                              style: const TextStyle(fontSize: 12.5),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded, size: 16),
                            onPressed: () =>
                                setState(() => _items.removeAt(idx)),
                          ),
                        ],
                      ),
                    ),
                ],
              ],
              const SizedBox(height: 8),
              TextField(
                controller: _taxCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Pajak / service (opsional, Rp)',
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _friendCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Tambah nama teman',
                      ),
                      onSubmitted: (_) => _addFriend(),
                    ),
                  ),
                  IconButton(
                    onPressed: _addFriend,
                    icon: const Icon(Icons.person_add_alt_1_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final p in _participants)
                    Chip(
                      label: Text(p.name),
                      onDeleted: p.id == 'me' || _participants.length <= 2
                          ? null
                          : () => setState(() => _participants.remove(p)),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: SakuColors.subtleSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: SakuColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Pratinjau Porsi Eksak',
                      style: TextStyle(
                        color: SakuColors.ink,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    for (final s in breakdown.shares)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(s.participantName, style: const TextStyle(fontSize: 12)),
                          Text(
                            SakuFormatters.rupiah(s.netShare),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _recordMyShare,
                title: const Text(
                  'Catat porsiku otomatis ke Transaksi',
                  style: TextStyle(fontSize: 12.5),
                ),
                onChanged: (v) => setState(() => _recordMyShare = v ?? true),
              ),
              const SizedBox(height: 6),
              PillButton(
                label: 'Simpan Patungan',
                expand: true,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModeBtn extends StatelessWidget {
  const _ModeBtn({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return BouncyTap(
      scaleDown: 0.96,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? SakuColors.inkFill : SakuColors.subtleSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? SakuColors.inkFill : SakuColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : SakuColors.inkSecondary,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
