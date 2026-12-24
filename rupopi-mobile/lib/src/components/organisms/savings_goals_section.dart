import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/rupopi_assets.dart';

import '../../data/savings_goal_model.dart';
import '../../data/wallet_model.dart';
import '../atoms/index.dart';
import '../molecules/index.dart';
import '../providers/finance_provider.dart';
import 'success_confirmation_overlay.dart';

class SavingsGoalsSection extends StatelessWidget {
  const SavingsGoalsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    final goals = provider.savingsGoals;
    final totalCollected = provider.totalSavingsCollected;
    final totalTarget = provider.totalSavingsTarget;
    final overallPct = totalTarget > 0
        ? ((totalCollected / totalTarget).clamp(0.0, 1.0) * 100).round()
        : 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Target Menabung',
                    style: TextStyle(
                      color: SakuColors.ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                  if (goals.isNotEmpty) ...[
                    const SizedBox(height: 1),
                    Text(
                      'Terkumpul ${SakuFormatters.compactRupiah(totalCollected)} dari ${SakuFormatters.compactRupiah(totalTarget)} ($overallPct%)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: SakuColors.inkMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            BouncyTap(
              onTap: () => _openAddGoalSheet(context),
              scaleDown: 0.95,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: SakuColors.ink,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add_rounded, size: 15, color: SakuColors.lime),
                    SizedBox(width: 4),
                    Text(
                      'Target Baru',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (goals.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
            decoration: BoxDecoration(
              color: SakuColors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: SakuColors.border),
            ),
            child: Column(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.asset(
                    RupopiAssets.featNabung,
                    width: 48,
                    height: 48,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Belum ada target',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: SakuColors.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Mulai sisihkan dana secara rutin untuk tujuanmu.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: SakuColors.inkMuted,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 14),
                PillButton(
                  label: 'Buat Target',
                  icon: Icons.add_rounded,
                  variant: PillButtonVariant.darkSolid,
                  compact: true,
                  onPressed: () => _openAddGoalSheet(context),
                ),
              ],
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: SakuColors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: SakuColors.border),
            ),
            child: Column(
              children: [
                for (var i = 0; i < goals.length; i++) ...[
                  SavingsGoalCard(
                    goal: goals[i],
                    embedded: true,
                    onDeposit: () => _openDepositSheet(context, goals[i]),
                    onTap: () => _openGoalDetailSheet(context, goals[i]),
                  ),
                  if (i < goals.length - 1)
                    const Divider(
                      height: 1,
                      indent: 16,
                      endIndent: 16,
                      color: SakuColors.border,
                    ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  void _openGoalDetailSheet(BuildContext context, SavingsGoalModel goal) {
    final provider = context.read<FinanceProvider>();
    final pct = (goal.progress * 100).round();
    final suggested = goal.suggestedMonthlyDeposit;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: SakuColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SheetHandle(),
                CategoryAvatar(
                  icon: goal.icon,
                  color: goal.color,
                  assetPath: goal.assetPath,
                  size: 56,
                ),
                const SizedBox(height: 10),
                Text(
                  goal.title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: SakuColors.ink,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${SakuFormatters.rupiah(goal.currentAmount)} dari ${SakuFormatters.rupiah(goal.targetAmount)} ($pct%)',
                  style: const TextStyle(
                    color: SakuColors.inkMuted,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  decoration: BoxDecoration(
                    color: SakuColors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: SakuColors.border),
                  ),
                  child: Column(
                    children: [
                      _GoalMetaLine(
                        label: 'Sisa Target',
                        value: SakuFormatters.rupiah(goal.remainingAmount),
                      ),
                      const Divider(
                        height: 1,
                        indent: 16,
                        endIndent: 16,
                        color: SakuColors.border,
                      ),
                      _GoalMetaLine(
                        label: 'Tenggat',
                        value: goal.deadline != null
                            ? SakuFormatters.shortDate(goal.deadline!)
                            : 'Fleksibel',
                      ),
                      if (suggested != null && suggested > 0) ...[
                        const Divider(
                          height: 1,
                          indent: 16,
                          endIndent: 16,
                          color: SakuColors.border,
                        ),
                        _GoalMetaLine(
                          label: 'Saran Setoran',
                          value: '${SakuFormatters.compactRupiah(suggested)}/bln',
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _openDepositSheet(context, goal);
                    },
                    icon: const Icon(
                      Icons.add_rounded,
                      size: 18,
                      color: SakuColors.lime,
                    ),
                    label: const Text(
                      'Setor Tabungan',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: SakuColors.ink,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 46,
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.of(ctx).pop();
                            _openGoalFormSheet(context, existing: goal);
                          },
                          icon: const Icon(
                            Icons.edit_outlined,
                            size: 16,
                            color: SakuColors.ink,
                          ),
                          label: const Text(
                            'Edit',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: SakuColors.ink,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            side: const BorderSide(color: SakuColors.border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 46,
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.of(ctx).pop();
                            provider.deleteSavingsGoal(goal.id);
                            SakuToast.show(
                              context,
                              title: 'Target "${goal.title}" Dihapus',
                              icon: Icons.delete_outline_rounded,
                            );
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
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            side: BorderSide(
                              color: SakuColors.danger.withValues(alpha: 0.28),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openDepositSheet(BuildContext context, SavingsGoalModel goal) {
    final provider = context.read<FinanceProvider>();
    final wallets = provider.wallets;
    if (wallets.isEmpty) return;

    final amountCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    var selectedWalletId = wallets.first.id;
    String? formError;
    const presets = [100000, 250000, 500000, 1000000];

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SakuColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final currentAmt = SakuFormatters.parseRupiahInput(amountCtrl.text);

            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  10,
                  20,
                  20 + MediaQuery.of(ctx).viewInsets.bottom,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SheetHandle(),
                      // Clean minimalist header with goal's Rupopi IP icon
                      Row(
                        children: [
                          CategoryAvatar(
                            icon: goal.icon,
                            color: goal.color,
                            assetPath: goal.assetPath,
                            size: 40,
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  goal.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: SakuColors.ink,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                                Text(
                                  'Sisa target ${SakuFormatters.compactRupiah(goal.remainingAmount)}',
                                  style: const TextStyle(
                                    color: SakuColors.inkMuted,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      // Open Hero Nominal Input
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        child: Column(
                          children: [
                            const Text(
                              'NOMINAL SETORAN',
                              style: TextStyle(
                                color: SakuColors.inkMuted,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.0,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                const Text(
                                  'Rp',
                                  style: TextStyle(
                                    color: SakuColors.inkMuted,
                                    fontSize: 19,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: IntrinsicWidth(
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        minWidth: 68,
                                        maxWidth: 240,
                                      ),
                                      child: TextField(
                                        controller: amountCtrl,
                                        textAlign: TextAlign.center,
                                        keyboardType:
                                            const TextInputType.numberWithOptions(
                                          decimal: false,
                                        ),
                                        inputFormatters: <TextInputFormatter>[
                                          RupiahInputFormatter(),
                                        ],
                                        onChanged: (_) => setModalState(
                                          () => formError = null,
                                        ),
                                        style: const TextStyle(
                                          color: SakuColors.ink,
                                          fontSize: 36,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -1.1,
                                          height: 1.1,
                                        ),
                                        decoration: InputDecoration(
                                          hintText: '0',
                                          hintStyle: TextStyle(
                                            color: SakuColors.inkMuted
                                                .withValues(alpha: 0.42),
                                            fontSize: 36,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: -1.1,
                                          ),
                                          isDense: true,
                                          contentPadding: EdgeInsets.zero,
                                          border: InputBorder.none,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            // Compact preset pills
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              alignment: WrapAlignment.center,
                              children: presets.map((preset) {
                                final isSel = currentAmt.round() == preset;
                                return GestureDetector(
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    final formatted =
                                        SakuFormatters.formatPlainNumber(preset);
                                    amountCtrl.value = TextEditingValue(
                                      text: formatted,
                                      selection: TextSelection.collapsed(
                                        offset: formatted.length,
                                      ),
                                    );
                                    setModalState(() => formError = null);
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 11,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isSel
                                          ? SakuColors.ink
                                          : SakuColors.surface,
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: isSel
                                            ? SakuColors.ink
                                            : SakuColors.border,
                                      ),
                                    ),
                                    child: Text(
                                      SakuFormatters.compactRupiah(
                                        preset.toDouble(),
                                      ),
                                      style: TextStyle(
                                        color: isSel
                                            ? Colors.white
                                            : SakuColors.inkSecondary,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),

                      // Single-row wallet selector
                      const Text(
                        'DARI DOMPET',
                        style: TextStyle(
                          color: SakuColors.inkMuted,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.0,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: wallets.map((w) {
                            final isSel = w.id == selectedWalletId;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: GestureDetector(
                                onTap: () => setModalState(
                                  () => selectedWalletId = w.id,
                                ),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 160),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 13,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSel
                                        ? SakuColors.ink
                                        : SakuColors.surface,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: isSel
                                          ? SakuColors.ink
                                          : SakuColors.border,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 7,
                                        height: 7,
                                        decoration: BoxDecoration(
                                          color: isSel
                                              ? SakuColors.lime
                                              : w.theme.accentColor,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 7),
                                      Text(
                                        '${w.name} (${SakuFormatters.compactRupiah(w.balance)})',
                                        style: TextStyle(
                                          color: isSel
                                              ? Colors.white
                                              : SakuColors.ink,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Minimalist inline hairline note field
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: SakuColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: SakuColors.border),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.notes_rounded,
                              size: 17,
                              color: SakuColors.inkMuted,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: noteCtrl,
                                style: const TextStyle(
                                  color: SakuColors.ink,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                ),
                                decoration: const InputDecoration(
                                  hintText: 'Catatan (opsional)',
                                  hintStyle: TextStyle(
                                    color: SakuColors.inkMuted,
                                    fontWeight: FontWeight.w400,
                                  ),
                                  isDense: true,
                                  contentPadding: EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                  border: InputBorder.none,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      FormValidationBanner(message: formError),

                      // Google Play-style Slide-to-Confirm CTA
                      SlideToConfirmButton(
                        label: 'Geser untuk setor',
                        onConfirmed: () async {
                          final amt = SakuFormatters.parseRupiahInput(
                            amountCtrl.text,
                          );
                          if (amt <= 0) {
                            setModalState(
                              () => formError =
                                  'Nominal setoran perlu diisi terlebih dahulu.',
                            );
                            SakuToast.warning(
                              ctx,
                              title: 'Nominal setoran perlu diisi',
                              subtitle:
                                  'Masukkan nominal lebih dari Rp 0 untuk menabung.',
                            );
                            return;
                          }
                          await provider.contributeToSavingsGoal(
                            goalId: goal.id,
                            walletId: selectedWalletId,
                            amount: amt,
                            note: noteCtrl.text.trim().isEmpty
                                ? null
                                : noteCtrl.text.trim(),
                          );
                          if (!ctx.mounted) return;
                          Navigator.of(ctx).pop();
                          if (context.mounted) {
                            await SuccessConfirmationOverlay.show(
                              context,
                              amount: amt,
                              title: 'Setoran Tabungan Berhasil',
                              subtitle: 'Ditambahkan ke ${goal.title}',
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

  void _openAddGoalSheet(BuildContext context) => _openGoalFormSheet(context);

  void _openGoalFormSheet(BuildContext context, {SavingsGoalModel? existing}) {
    final isEdit = existing != null;
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final targetCtrl = TextEditingController(
      text: (existing != null && existing.targetAmount > 0)
          ? SakuFormatters.formatPlainNumber(existing.targetAmount)
          : '',
    );
    final initialCtrl = TextEditingController(
      text: (existing != null && existing.currentAmount > 0)
          ? SakuFormatters.formatPlainNumber(existing.currentAmount)
          : '',
    );
    var selectedColor = existing?.colorHex ?? '#FFC546';
    var selectedIcon = existing?.iconKey ?? 'savings';
    String? formError;
    DateTime? selectedDeadline = isEdit
        ? existing.deadline
        : DateTime.now().add(const Duration(days: 180));

    const colorOptions = ['#FFC546', '#41CAFA', '#3DBE8B', '#6B4CC4', '#E07843'];
    const iconOptions = [
      ('savings', 'Tabungan'),
      ('shield', 'Dana Darurat'),
      ('flight', 'Liburan'),
      ('laptop', 'Gadget'),
      ('home', 'Rumah'),
      ('car', 'Kendaraan'),
      ('education', 'Pendidikan'),
      ('ring', 'Impian'),
    ];

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SakuColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  10,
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
                              isEdit
                                  ? RupopiAssets.featNabung
                                  : RupopiAssets.featTargetBaru,
                              width: 38,
                              height: 38,
                              fit: BoxFit.cover,
                            ),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isEdit ? 'Edit Target' : 'Target Baru',
                                  style: const TextStyle(
                                    color: SakuColors.ink,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                                Text(
                                  isEdit
                                      ? 'Sesuaikan nominal, terkumpul, atau tenggat'
                                      : 'Tentukan nominal & tenggat tabungan',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: SakuColors.inkMuted,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      // Open Hero Target Amount
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Column(
                          children: [
                            const Text(
                              'NOMINAL TARGET',
                              style: TextStyle(
                                color: SakuColors.inkMuted,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.0,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                const Text(
                                  'Rp',
                                  style: TextStyle(
                                    color: SakuColors.inkMuted,
                                    fontSize: 19,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: IntrinsicWidth(
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        minWidth: 68,
                                        maxWidth: 240,
                                      ),
                                      child: TextField(
                                        controller: targetCtrl,
                                        textAlign: TextAlign.center,
                                        keyboardType:
                                            const TextInputType.numberWithOptions(
                                          decimal: false,
                                        ),
                                        inputFormatters: <TextInputFormatter>[
                                          RupiahInputFormatter(),
                                        ],
                                        onChanged: (_) {
                                          if (formError != null) {
                                            setModalState(
                                              () => formError = null,
                                            );
                                          }
                                        },
                                        style: const TextStyle(
                                          color: SakuColors.ink,
                                          fontSize: 34,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -1.0,
                                          height: 1.1,
                                        ),
                                        decoration: InputDecoration(
                                          hintText: '0',
                                          hintStyle: TextStyle(
                                            color: SakuColors.inkMuted
                                                .withValues(alpha: 0.42),
                                            fontSize: 34,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: -1.0,
                                          ),
                                          isDense: true,
                                          contentPadding: EdgeInsets.zero,
                                          border: InputBorder.none,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // Single clean hairline grouped details card
                      Container(
                        decoration: BoxDecoration(
                          color: SakuColors.surface,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: SakuColors.border),
                        ),
                        child: Column(
                          children: [
                            _SheetFieldRow(
                              icon: Icons.flag_outlined,
                              label: 'Nama Target',
                              child: TextField(
                                controller: titleCtrl,
                                onChanged: (_) {
                                  if (formError != null) {
                                    setModalState(() => formError = null);
                                  }
                                },
                                style: const TextStyle(
                                  color: SakuColors.ink,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                                decoration: const InputDecoration(
                                  hintText: 'Dana Darurat, Liburan...',
                                  hintStyle: TextStyle(
                                    color: SakuColors.inkMuted,
                                    fontWeight: FontWeight.w400,
                                  ),
                                  isDense: true,
                                  contentPadding: EdgeInsets.zero,
                                  border: InputBorder.none,
                                ),
                              ),
                            ),
                            const Divider(
                              height: 1,
                              indent: 46,
                              color: SakuColors.border,
                            ),
                            _SheetFieldRow(
                              icon: Icons.savings_outlined,
                              label: isEdit
                                  ? 'Terkumpul Saat Ini'
                                  : 'Tabungan Awal',
                              child: Row(
                                children: [
                                  const Text(
                                    'Rp ',
                                    style: TextStyle(
                                      color: SakuColors.inkMuted,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Expanded(
                                    child: TextField(
                                      controller: initialCtrl,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                        decimal: false,
                                      ),
                                      inputFormatters: <TextInputFormatter>[
                                        RupiahInputFormatter(),
                                      ],
                                      style: const TextStyle(
                                        color: SakuColors.ink,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      decoration: InputDecoration(
                                        hintText: isEdit ? '0' : '0 (opsional)',
                                        hintStyle: const TextStyle(
                                          color: SakuColors.inkMuted,
                                          fontWeight: FontWeight.w400,
                                        ),
                                        isDense: true,
                                        contentPadding: EdgeInsets.zero,
                                        border: InputBorder.none,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Divider(
                              height: 1,
                              indent: 46,
                              color: SakuColors.border,
                            ),
                            InkWell(
                              onTap: () async {
                                final now = DateTime.now();
                                final initial = selectedDeadline ??
                                    now.add(const Duration(days: 180));
                                final firstDate = initial.isBefore(now)
                                    ? initial
                                    : now;
                                final picked = await showDatePicker(
                                  context: ctx,
                                  initialDate: initial,
                                  firstDate: firstDate,
                                  lastDate: now.add(
                                    const Duration(days: 3650),
                                  ),
                                );
                                if (picked != null) {
                                  setModalState(
                                    () => selectedDeadline = picked,
                                  );
                                }
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 13,
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.calendar_today_outlined,
                                      size: 17,
                                      color: SakuColors.inkMuted,
                                    ),
                                    const SizedBox(width: 13),
                                    const Expanded(
                                      child: Text(
                                        'Tenggat',
                                        style: TextStyle(
                                          color: SakuColors.inkMuted,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      selectedDeadline != null
                                          ? SakuFormatters.shortDate(
                                              selectedDeadline!,
                                            )
                                          : 'Fleksibel',
                                      style: const TextStyle(
                                        color: SakuColors.ink,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    if (selectedDeadline != null) ...[
                                      const SizedBox(width: 6),
                                      GestureDetector(
                                        onTap: () => setModalState(
                                          () => selectedDeadline = null,
                                        ),
                                        child: const Icon(
                                          Icons.close_rounded,
                                          size: 16,
                                          color: SakuColors.inkMuted,
                                        ),
                                      ),
                                    ] else ...[
                                      const SizedBox(width: 4),
                                      const Icon(
                                        Icons.chevron_right_rounded,
                                        size: 17,
                                        color: SakuColors.inkMuted,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Custom Rupopi IP Icon + Color pickers
                      const Text(
                        'IKON TARGET',
                        style: TextStyle(
                          color: SakuColors.inkMuted,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.0,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: iconOptions.map((item) {
                          final isSel = item.$1 == selectedIcon;
                          final assetPath =
                              SavingsGoalModel.assetPathForIconKey(item.$1);
                          return Tooltip(
                            message: item.$2,
                            child: GestureDetector(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setModalState(() => selectedIcon = item.$1);
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                padding: const EdgeInsets.all(2.5),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(15),
                                  border: Border.all(
                                    color: isSel
                                        ? SakuColors.ink
                                        : Colors.transparent,
                                    width: 2.2,
                                  ),
                                ),
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: Image.asset(
                                        assetPath,
                                        width: 42,
                                        height: 42,
                                        fit: BoxFit.cover,
                                        filterQuality: FilterQuality.medium,
                                      ),
                                    ),
                                    if (isSel)
                                      Positioned(
                                        right: -4,
                                        bottom: -4,
                                        child: Container(
                                          width: 17,
                                          height: 17,
                                          decoration: BoxDecoration(
                                            color: SakuColors.ink,
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: SakuColors.surface,
                                              width: 1.8,
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.check_rounded,
                                            size: 10,
                                            color: SakuColors.lime,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: colorOptions.map((hex) {
                          final c = Color(
                            int.parse('FF${hex.replaceAll('#', '')}', radix: 16),
                          );
                          final isSel = hex == selectedColor;
                          return Padding(
                            padding: const EdgeInsets.only(right: 10),
                            child: GestureDetector(
                              onTap: () =>
                                  setModalState(() => selectedColor = hex),
                              child: Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: c,
                                  shape: BoxShape.circle,
                                  border: isSel
                                      ? Border.all(
                                          color: SakuColors.ink,
                                          width: 2.5,
                                        )
                                      : null,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 18),
                      FormValidationBanner(message: formError),

                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton(
                          onPressed: () async {
                            final target = SakuFormatters.parseRupiahInput(
                              targetCtrl.text,
                            );
                            final missingTitle = titleCtrl.text.trim().isEmpty;
                            final missingTarget = target <= 0;
                            if (missingTitle || missingTarget) {
                              final (alertTitle, alertMsg) =
                                  (missingTitle && missingTarget)
                                      ? (
                                          'Lengkapi data target',
                                          'Nominal target dan nama target perlu diisi.',
                                        )
                                      : missingTarget
                                          ? (
                                              'Nominal target perlu diisi',
                                              'Masukkan nominal target lebih dari Rp 0.',
                                            )
                                          : (
                                              'Nama target perlu diisi',
                                              'Tulis nama target tabunganmu terlebih dahulu.',
                                            );
                              setModalState(() => formError = alertMsg);
                              SakuToast.warning(
                                ctx,
                                title: alertTitle,
                                subtitle: alertMsg,
                              );
                              return;
                            }
                            final initAmt = SakuFormatters.parseRupiahInput(
                              initialCtrl.text,
                            );
                            final goalTitle = titleCtrl.text.trim();
                            final provider = context.read<FinanceProvider>();
                            if (isEdit) {
                              await provider.updateSavingsGoal(
                                goalId: existing.id,
                                title: goalTitle,
                                targetAmount: target,
                                currentAmount: initAmt,
                                deadline: selectedDeadline,
                                clearDeadline: selectedDeadline == null,
                                colorHex: selectedColor,
                                iconKey: selectedIcon,
                              );
                            } else {
                              await provider.addSavingsGoal(
                                title: goalTitle,
                                targetAmount: target,
                                initialAmount: initAmt,
                                deadline: selectedDeadline,
                                colorHex: selectedColor,
                                iconKey: selectedIcon,
                              );
                            }
                            if (ctx.mounted) Navigator.of(ctx).pop();
                            if (context.mounted) {
                              SakuToast.show(
                                context,
                                title: isEdit
                                    ? 'Target "$goalTitle" Diperbarui'
                                    : 'Target "$goalTitle" Dibuat',
                                subtitle: isEdit
                                    ? '${SakuFormatters.rupiah(initAmt)} / ${SakuFormatters.rupiah(target)}'
                                    : 'Target ${SakuFormatters.rupiah(target)}',
                              );
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: SakuColors.ink,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                          child: Text(
                            isEdit ? 'Simpan Perubahan' : 'Simpan Target',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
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

class _SheetFieldRow extends StatelessWidget {
  const _SheetFieldRow({
    required this.icon,
    required this.label,
    required this.child,
  });

  final IconData icon;
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, size: 17, color: SakuColors.inkMuted),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: SakuColors.inkMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                child,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GoalMetaLine extends StatelessWidget {
  const _GoalMetaLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Text(
            label,
            style: const TextStyle(
              color: SakuColors.inkMuted,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: SakuColors.ink,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
