import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';

import '../../data/savings_goal_model.dart';
import '../atoms/index.dart';
import '../molecules/index.dart';
import '../providers/finance_provider.dart';
import 'social_share_studio_page.dart';
import 'success_confirmation_overlay.dart';

/// Rincian satu target tabungan beserta riwayat setorannya.
class SavingsGoalPage extends StatelessWidget {
  const SavingsGoalPage({super.key, required this.goal});

  final SavingsGoalModel goal;

  static Future<void> open(BuildContext context, SavingsGoalModel goal) =>
      SakuPage.open<void>(context, (_) => SavingsGoalPage(goal: goal));

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    // Yang terbaru dari penyimpanan. Isi awal dipakai sesaat ketika targetnya
    // dihapus dan halaman ini sedang menutup.
    final goal =
        provider.savingsGoals.where((g) => g.id == this.goal.id).firstOrNull ??
        this.goal;
    final percent = (goal.progress * 100).round();
    final suggested = goal.suggestedMonthlyDeposit;
    final contributions = [...goal.contributions]
      ..sort((a, b) => b.contributedAt.compareTo(a.contributedAt));

    return SakuPage(
      title: 'Target Tabungan',
      trailing: RoundIconButton(
        icon: Icons.ios_share_rounded,
        label: 'Bagikan progres tabungan',
        onTap: () => SocialShareStudioPage.openGoalAchieved(context, goal: goal),
      ),
      footer: goal.isCompleted
          ? Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 50,
                    child: OutlinedButton(
                      onPressed: () => SavingsDepositPage.open(context, goal),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: SakuColors.ink,
                        side: const BorderSide(color: SakuColors.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      child: const Text(
                        'Setor Lagi',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: PillButton(
                    label: 'Bagikan Pencapaian',
                    icon: Icons.ios_share_rounded,
                    expand: true,
                    onPressed: () => SocialShareStudioPage.openGoalAchieved(
                      context,
                      goal: goal,
                    ),
                  ),
                ),
              ],
            )
          : PillButton(
              label: 'Setor Tabungan',
              icon: Icons.add_rounded,
              expand: true,
              onPressed: () => SavingsDepositPage.open(context, goal),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageIntro(
            leading: CategoryAvatar(
              icon: goal.icon,
              color: goal.color,
              assetPath: goal.assetPath,
              size: 72,
            ),
            title: goal.title,
          ),
          const SizedBox(height: 22),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    SakuFormatters.rupiah(goal.currentAmount),
                    style: const TextStyle(
                      color: SakuColors.ink,
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.9,
                      height: 1.1,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '$percent%',
                style: const TextStyle(
                  color: SakuColors.ink,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: goal.progress.clamp(0.0, 1.0),
              minHeight: 12,
              color: goal.color,
              backgroundColor: SakuColors.softSurface,
              semanticsLabel: 'Kemajuan target',
            ),
          ),
          const SizedBox(height: 10),
          Text(
            goal.isCompleted
                ? 'Targetnya sudah tercapai.'
                : 'Kurang ${SakuFormatters.rupiah(goal.remainingAmount)} lagi',
            style: const TextStyle(
              color: SakuColors.inkMuted,
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 24),
          FormGroup(
            indent: 16,
            children: [
              DetailRow(
                label: 'Target',
                value: SakuFormatters.rupiah(goal.targetAmount),
              ),
              DetailRow(
                label: 'Tenggat',
                value: goal.deadline != null
                    ? SakuFormatters.shortDate(goal.deadline!)
                    : 'Fleksibel',
              ),
              if (suggested != null && suggested > 0)
                DetailRow(
                  label: 'Saran setoran',
                  value: '${SakuFormatters.rupiah(suggested)} per bulan',
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _OutlinedAction(
                  label: 'Edit',
                  icon: Icons.edit_outlined,
                  onPressed: () =>
                      SavingsGoalFormPage.open(context, existing: goal),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _OutlinedAction(
                  label: 'Hapus',
                  icon: Icons.delete_outline_rounded,
                  color: SakuColors.danger,
                  onPressed: () async {
                    final confirmed = await confirmDelete(
                      context,
                      title: 'Hapus target ini?',
                      message: 'Catatan setorannya ikut terhapus. Saldo '
                          'dompetmu tidak berubah.',
                    );
                    if (!confirmed || !context.mounted) return;
                    final isDeleted = await trySaving(
                      context,
                      () => provider.deleteSavingsGoal(goal.id),
                    );
                    if (!isDeleted || !context.mounted) return;
                    Navigator.of(context).pop();
                    SakuToast.show(
                      context,
                      title: 'Target "${goal.title}" Dihapus',
                      icon: Icons.delete_outline_rounded,
                    );
                  },
                ),
              ),
            ],
          ),
          if (contributions.isNotEmpty) ...[
            const SizedBox(height: 30),
            const FieldLabel('Riwayat setoran'),
            FormGroup(
              indent: 16,
              children: [
                for (final item in contributions)
                  _ContributionRow(
                    contribution: item,
                    walletName: provider.walletsById[item.walletId]?.name,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _OutlinedAction extends StatelessWidget {
  const _OutlinedAction({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.color = SakuColors.ink,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 17, color: color),
      label: Text(label, style: TextStyle(color: color, fontSize: 14)),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        side: BorderSide(
          color: color == SakuColors.ink
              ? SakuColors.border
              : color.withValues(alpha: 0.28),
        ),
      ),
    );
  }
}

class _ContributionRow extends StatelessWidget {
  const _ContributionRow({
    required this.contribution,
    required this.walletName,
  });

  final SavingsContribution contribution;
  final String? walletName;

  @override
  Widget build(BuildContext context) {
    final note = contribution.note?.trim() ?? '';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  note.isEmpty ? 'Setoran' : note,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: SakuColors.ink,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    SakuFormatters.shortDate(contribution.contributedAt),
                    ?walletName,
                  ].join(', '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: SakuColors.inkMuted,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            '+${SakuFormatters.rupiah(contribution.amount)}',
            style: const TextStyle(
              color: SakuColors.positive,
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// Menyetor uang dari dompet ke satu target.
class SavingsDepositPage extends StatefulWidget {
  const SavingsDepositPage({super.key, required this.goal});

  final SavingsGoalModel goal;

  static Future<void> open(BuildContext context, SavingsGoalModel goal) async {
    if (context.read<FinanceProvider>().wallets.isEmpty) return;
    await SakuPage.open<void>(context, (_) => SavingsDepositPage(goal: goal));
  }

  @override
  State<SavingsDepositPage> createState() => _SavingsDepositPageState();
}

class _SavingsDepositPageState extends State<SavingsDepositPage> {
  static const _presets = <AmountPreset>[
    (label: null, value: 100000),
    (label: null, value: 250000),
    (label: null, value: 500000),
    (label: null, value: 1000000),
  ];

  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  late String _walletId = context.read<FinanceProvider>().wallets.first.id;
  String? _formError;

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final amount = SakuFormatters.parseRupiahInput(_amountCtrl.text);
    if (amount <= 0) {
      setState(
        () => _formError = 'Nominal setoran perlu diisi terlebih dahulu.',
      );
      SakuToast.warning(
        context,
        title: 'Nominal setoran perlu diisi',
        subtitle: 'Masukkan nominal lebih dari Rp 0 untuk menabung.',
      );
      return;
    }
    final note = _noteCtrl.text.trim();
    final finance = context.read<FinanceProvider>();
    final isSaved = await trySaving(
      context,
      () => finance.contributeToSavingsGoal(
        goalId: widget.goal.id,
        walletId: _walletId,
        amount: amount,
        note: note.isEmpty ? null : note,
      ),
    );
    if (!mounted || !isSaved) return;
    Navigator.of(context).pop();
    await SuccessConfirmationOverlay.show(
      context,
      amount: amount,
      title: 'Setoran Tabungan Berhasil',
      subtitle: 'Ditambahkan ke ${widget.goal.title}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final goal = widget.goal;
    final suggested = goal.suggestedMonthlyDeposit;
    return SakuPage(
      title: 'Setor Tabungan',
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FormValidationBanner(message: _formError),
          SlideToConfirmButton(
            label: 'Geser untuk setor',
            onConfirmed: _submit,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageIntro(
            leading: CategoryAvatar(
              icon: goal.icon,
              color: goal.color,
              assetPath: goal.assetPath,
              size: 60,
            ),
            title: goal.title,
            subtitle: 'Kurang ${SakuFormatters.rupiah(goal.remainingAmount)}',
          ),
          const SizedBox(height: 28),
          AmountField(
            controller: _amountCtrl,
            label: 'Nominal setoran',
            helper: suggested != null && suggested > 0
                ? 'Saran ${SakuFormatters.rupiah(suggested)} per bulan'
                : null,
            presets: _presets,
            onChanged: () => setState(() => _formError = null),
          ),
          const SizedBox(height: 30),
          const FieldLabel('Dari dompet'),
          WalletChoiceStrip(
            wallets: context.watch<FinanceProvider>().wallets,
            selectedId: _walletId,
            onSelected: (id) => setState(() => _walletId = id),
          ),
          const SizedBox(height: 24),
          FormGroup(
            children: [
              FormTextRow(
                icon: Icons.notes_rounded,
                label: 'Catatan',
                hint: 'Opsional',
                controller: _noteCtrl,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Membuat target baru atau mengubah yang sudah ada.
class SavingsGoalFormPage extends StatefulWidget {
  const SavingsGoalFormPage({super.key, this.existing});

  final SavingsGoalModel? existing;

  static Future<void> open(
    BuildContext context, {
    SavingsGoalModel? existing,
  }) => SakuPage.open<void>(
    context,
    (_) => SavingsGoalFormPage(existing: existing),
  );

  @override
  State<SavingsGoalFormPage> createState() => _SavingsGoalFormPageState();
}

class _SavingsGoalFormPageState extends State<SavingsGoalFormPage> {
  static const _colors = [
    '#FFC546',
    '#41CAFA',
    '#3DBE8B',
    '#6B4CC4',
    '#E07843',
  ];
  static const _icons = [
    ('savings', 'Tabungan'),
    ('shield', 'Dana Darurat'),
    ('flight', 'Liburan'),
    ('laptop', 'Gadget'),
    ('home', 'Rumah'),
    ('car', 'Kendaraan'),
    ('education', 'Pendidikan'),
    ('ring', 'Impian'),
  ];

  late final _titleCtrl = TextEditingController(
    text: widget.existing?.title ?? '',
  );
  late final _targetCtrl = _amountController(widget.existing?.targetAmount);
  late final _collectedCtrl = _amountController(widget.existing?.currentAmount);
  late String _color = widget.existing?.colorHex ?? _colors.first;
  late String _icon = widget.existing?.iconKey ?? _icons.first.$1;
  late DateTime? _deadline = _isEdit
      ? widget.existing!.deadline
      : DateTime.now().add(const Duration(days: 180));
  String? _formError;

  bool get _isEdit => widget.existing != null;

  static TextEditingController _amountController(double? amount) =>
      TextEditingController(
        text: amount != null && amount > 0
            ? SakuFormatters.formatPlainNumber(amount)
            : '',
      );

  @override
  void dispose() {
    _titleCtrl.dispose();
    _targetCtrl.dispose();
    _collectedCtrl.dispose();
    super.dispose();
  }

  void _clearError() => setState(() => _formError = null);

  Future<void> _pickDeadline() async {
    final now = DateTime.now();
    final initial = _deadline ?? now.add(const Duration(days: 180));
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: initial.isBefore(now) ? initial : now,
      lastDate: now.add(const Duration(days: 3650)),
    );
    if (picked != null && mounted) setState(() => _deadline = picked);
  }

  Future<void> _submit() async {
    final target = SakuFormatters.parseRupiahInput(_targetCtrl.text);
    final title = _titleCtrl.text.trim();
    if (title.isEmpty || target <= 0) {
      final (heading, message) = switch ((title.isEmpty, target <= 0)) {
        (true, true) => (
          'Lengkapi data target',
          'Nominal target dan nama target perlu diisi.',
        ),
        (false, _) => (
          'Nominal target perlu diisi',
          'Masukkan nominal target lebih dari Rp 0.',
        ),
        _ => (
          'Nama target perlu diisi',
          'Tulis nama target tabunganmu terlebih dahulu.',
        ),
      };
      setState(() => _formError = message);
      SakuToast.warning(context, title: heading, subtitle: message);
      return;
    }

    final collected = SakuFormatters.parseRupiahInput(_collectedCtrl.text);
    final provider = context.read<FinanceProvider>();
    final existing = widget.existing;
    final isSaved = await trySaving(
      context,
      () => existing != null
          ? provider.updateSavingsGoal(
              goalId: existing.id,
              title: title,
              targetAmount: target,
              currentAmount: collected,
              deadline: _deadline,
              clearDeadline: _deadline == null,
              colorHex: _color,
              iconKey: _icon,
            )
          : provider.addSavingsGoal(
              title: title,
              targetAmount: target,
              initialAmount: collected,
              deadline: _deadline,
              colorHex: _color,
              iconKey: _icon,
            ),
    );
    if (!mounted || !isSaved) return;
    Navigator.of(context).pop();
    SakuToast.show(
      context,
      title: 'Target "$title" ${_isEdit ? 'Diperbarui' : 'Dibuat'}',
      subtitle: _isEdit
          ? '${SakuFormatters.rupiah(collected)} / ${SakuFormatters.rupiah(target)}'
          : 'Target ${SakuFormatters.rupiah(target)}',
    );
  }

  @override
  Widget build(BuildContext context) {
    return SakuPage(
      title: _isEdit ? 'Edit Target' : 'Target Baru',
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FormValidationBanner(message: _formError),
          PillButton(
            label: _isEdit ? 'Simpan Perubahan' : 'Simpan Target',
            expand: true,
            onPressed: _submit,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          AmountField(
            controller: _targetCtrl,
            label: 'Nominal target',
            onChanged: _clearError,
          ),
          const SizedBox(height: 28),
          FormGroup(
            children: [
              FormTextRow(
                icon: Icons.flag_outlined,
                label: 'Nama Target',
                hint: 'Dana Darurat, Liburan...',
                controller: _titleCtrl,
                onChanged: _clearError,
              ),
              FormTextRow(
                icon: Icons.savings_outlined,
                label: _isEdit ? 'Terkumpul Saat Ini' : 'Tabungan Awal',
                hint: _isEdit ? '0' : '0 (opsional)',
                controller: _collectedCtrl,
                isCurrency: true,
              ),
              FormValueRow(
                icon: Icons.calendar_today_outlined,
                label: 'Tenggat',
                value: _deadline != null
                    ? SakuFormatters.shortDate(_deadline!)
                    : 'Fleksibel',
                onTap: _pickDeadline,
                trailing: _deadline == null
                    ? null
                    : IconButton(
                        tooltip: 'Hapus tenggat',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => setState(() => _deadline = null),
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: SakuColors.inkMuted,
                        ),
                      ),
              ),
            ],
          ),
          const SizedBox(height: 26),
          const FieldLabel('Gambar'),
          Wrap(
            spacing: 6,
            runSpacing: 8,
            children: [
              for (final (key, label) in _icons)
                Tooltip(
                  message: label,
                  child: Semantics(
                    button: true,
                    selected: key == _icon,
                    label: label,
                    child: GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _icon = key);
                      },
                      child: PictureChoiceFrame(
                        selected: key == _icon,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.asset(
                            SavingsGoalModel.assetPathForIconKey(key),
                            width: 48,
                            height: 48,
                            fit: BoxFit.cover,
                            filterQuality: FilterQuality.medium,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 24),
          const FieldLabel('Warna'),
          Row(
            children: [
              for (final hex in _colors)
                ColorChoice(
                  colors: [
                    Color(int.parse('FF${hex.substring(1)}', radix: 16)),
                  ],
                  selected: hex == _color,
                  onTap: () => setState(() => _color = hex),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
