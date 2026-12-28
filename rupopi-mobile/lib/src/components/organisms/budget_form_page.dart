import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';

import '../../data/budget_model.dart';
import '../../data/category_catalog.dart';
import '../atoms/index.dart';
import '../molecules/index.dart';
import '../providers/finance_provider.dart';

/// Mengatur batas pengeluaran bulanan satu kategori.
class BudgetFormPage extends StatefulWidget {
  const BudgetFormPage({super.key, this.existing});

  final BudgetModel? existing;

  static Future<void> open(BuildContext context, {BudgetModel? existing}) =>
      SakuPage.open<void>(context, (_) => BudgetFormPage(existing: existing));

  @override
  State<BudgetFormPage> createState() => _BudgetFormPageState();
}

class _BudgetFormPageState extends State<BudgetFormPage> {
  late final _limitCtrl = TextEditingController(
    text: widget.existing == null
        ? ''
        : SakuFormatters.formatPlainNumber(widget.existing!.limitAmount),
  );
  late String _categoryId = widget.existing?.categoryId ?? 'food';
  late double _threshold = widget.existing?.warningThreshold ?? 0.80;
  String? _limitError;

  @override
  void dispose() {
    _limitCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final limit = SakuFormatters.parseRupiahInput(_limitCtrl.text);
    if (limit <= 0) {
      setState(() => _limitError = 'Limit pengeluaran perlu diisi');
      SakuToast.warning(
        context,
        title: 'Limit budget perlu diisi',
        subtitle: 'Masukkan nominal batas pengeluaran lebih dari Rp 0.',
      );
      return;
    }
    final finance = context.read<FinanceProvider>();
    final isSaved = await trySaving(
      context,
      () => finance.upsertBudget(
        categoryId: _categoryId,
        limitAmount: limit,
        warningThreshold: _threshold,
      ),
    );
    if (!mounted || !isSaved) return;
    Navigator.of(context).pop();
    SakuToast.show(
      context,
      title: 'Budget ${CategoryCatalog.byId(_categoryId).label} Tersimpan',
      subtitle: 'Limit ${SakuFormatters.rupiah(limit)}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    final categories = CategoryCatalog.expenseCategories
        .where((c) => c.id != 'savings_out')
        .toList();
    final spent = provider.currentMonthSpendByCategory[_categoryId] ?? 0;
    final limit = SakuFormatters.parseRupiahInput(_limitCtrl.text);

    return SakuPage(
      title: widget.existing == null ? 'Atur Budget' : 'Ubah Budget',
      footer: PillButton(
        label: 'Simpan Budget',
        expand: true,
        onPressed: _submit,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          AmountField(
            controller: _limitCtrl,
            label: 'Limit per bulan',
            errorText: _limitError,
            helper: spent > 0
                ? 'Bulan ini sudah terpakai ${SakuFormatters.rupiah(spent)}'
                : null,
            onChanged: () => setState(() => _limitError = null),
          ),
          const SizedBox(height: 30),
          const FieldLabel('Kategori'),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth > 460 ? 6 : 4;
              return Wrap(
                runSpacing: 14,
                children: [
                  for (final category in categories)
                    CategoryChoice(
                      category: category,
                      width: (constraints.maxWidth / columns).floorToDouble(),
                      selected: category.id == _categoryId,
                      onTap: () => setState(() => _categoryId = category.id),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 28),
          FieldLabel(
            'Ingatkan saat terpakai',
            trailing:
                '${(_threshold * 100).round()}%'
                '${limit > 0 ? ', ${SakuFormatters.compactRupiah(limit * _threshold)}' : ''}',
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 6,
              activeTrackColor: SakuColors.ink,
              inactiveTrackColor: SakuColors.border,
              thumbColor: SakuColors.ink,
              tickMarkShape: SliderTickMarkShape.noTickMark,
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 20),
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
            ),
            child: Slider(
              value: _threshold,
              min: 0.50,
              max: 0.95,
              divisions: 9,
              label: '${(_threshold * 100).round()}%',
              onChanged: (value) => setState(() => _threshold = value),
            ),
          ),
        ],
      ),
    );
  }
}
