import 'package:flutter/material.dart';
import 'package:sakuflow/src/data/shared_wallet_model.dart';
import 'package:sakuflow/src/data/transaction_model.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/feature_environment.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/shared_wallet_monitor_prefs.dart';

import '../atoms/bouncy_tap.dart';
import '../atoms/pill_button.dart';
import 'pro_feature_gate_sheet.dart';

/// Kartu pemantauan Mode Partner (opt-in) & Mode Orang Tua · Uang Saku Anak
/// pada halaman Dompet Bersama (tergerbang feature flag `sharedWalletsExpanded`).
class SharedWalletMonitorCard extends StatefulWidget {
  const SharedWalletMonitorCard({
    super.key,
    required this.wallet,
    required this.entries,
    required this.access,
    required this.onTopUpAllowance,
    this.now,
  });

  final SharedWalletModel wallet;
  final List<SharedEntry> entries;
  final RupopiFeatureAccess access;
  final VoidCallback onTopUpAllowance;
  final DateTime? now;

  @override
  State<SharedWalletMonitorCard> createState() =>
      _SharedWalletMonitorCardState();
}

class _SharedWalletMonitorCardState extends State<SharedWalletMonitorCard> {
  SharedWalletMonitorConfig _config = const SharedWalletMonitorConfig();
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant SharedWalletMonitorCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.wallet.id != widget.wallet.id) {
      _load();
    }
  }

  Future<void> _load() async {
    final loaded = await SharedWalletMonitorPrefs.load(widget.wallet.id);
    if (!mounted) return;
    setState(() {
      _config = loaded;
      _loaded = true;
    });
  }

  Future<void> _openConfigSheet() async {
    if (!widget.access.isAllowed) {
      await ProFeatureGateSheet.show(context, access: widget.access);
      return;
    }

    var mode = _config.mode;
    final limitCtrl = TextEditingController(
      text: (mode == SharedWalletCollabMode.parentChild
              ? _config.weeklyAllowanceLimit
              : _config.monthlyPartnerLimit)
          .round()
          .toString(),
    );
    final labelCtrl = TextEditingController(text: _config.monitoredMemberName);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SakuColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheet) => SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              14,
              20,
              MediaQuery.of(sheetCtx).viewInsets.bottom + 20,
            ),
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
                  'Mode Pantau Dompet Bersama',
                  style: TextStyle(
                    color: SakuColors.ink,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Pilih mode Partner (opt-in) atau Orang Tua untuk memantau uang saku anak secara transparan.',
                  style: TextStyle(
                    color: SakuColors.inkMuted,
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                for (final option in SharedWalletCollabMode.values) ...[
                  BouncyTap(
                    scaleDown: 0.98,
                    onTap: () => setSheet(() => mode = option),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: mode == option
                            ? SakuColors.inkFill
                            : SakuColors.subtleSurface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: mode == option
                              ? SakuColors.inkFill
                              : SakuColors.border,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            option.label,
                            style: TextStyle(
                              color: mode == option
                                  ? Colors.white
                                  : SakuColors.ink,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            option.shortDesc,
                            style: TextStyle(
                              color: mode == option
                                  ? Colors.white.withValues(alpha: 0.8)
                                  : SakuColors.inkMuted,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (mode != SharedWalletCollabMode.general) ...[
                  const SizedBox(height: 6),
                  TextField(
                    controller: limitCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: mode == SharedWalletCollabMode.parentChild
                          ? 'Batas uang saku per minggu (Rp)'
                          : 'Target pengeluaran bersama per bulan (Rp)',
                    ),
                  ),
                  if (mode == SharedWalletCollabMode.parentChild) ...[
                    const SizedBox(height: 8),
                    TextField(
                      controller: labelCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Label anak / penerima (opsional)',
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: 16),
                PillButton(
                  label: 'Simpan Mode',
                  expand: true,
                  onPressed: () async {
                    final parsed =
                        double.tryParse(
                          limitCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''),
                        ) ??
                        0;
                    final next = _config.copyWith(
                      mode: mode,
                      weeklyAllowanceLimit:
                          mode == SharedWalletCollabMode.parentChild
                          ? parsed
                          : _config.weeklyAllowanceLimit,
                      monthlyPartnerLimit:
                          mode == SharedWalletCollabMode.partner
                          ? parsed
                          : _config.monthlyPartnerLimit,
                      monitoredMemberName: labelCtrl.text.trim(),
                    );
                    await SharedWalletMonitorPrefs.save(widget.wallet.id, next);
                    if (!mounted) return;
                    setState(() => _config = next);
                    if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
    limitCtrl.dispose();
    labelCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.access.isEnvironmentEnabled || !_loaded) {
      return const SizedBox.shrink();
    }

    final ref = widget.now ?? DateTime.now();
    final weekStart = DateTime(ref.year, ref.month, ref.day)
        .subtract(const Duration(days: 6));
    final monthStart = DateTime(ref.year, ref.month);

    var weekSpent = 0.0;
    var monthSpent = 0.0;
    for (final entry in widget.entries) {
      final tx = entry.transaction;
      if (tx.type != TransactionType.expense) continue;
      if (!tx.occurredAt.isBefore(weekStart)) weekSpent += tx.amount;
      if (!tx.occurredAt.isBefore(monthStart)) monthSpent += tx.amount;
    }

    if (_config.mode == SharedWalletCollabMode.general) {
      return BouncyTap(
        scaleDown: 0.98,
        onTap: _openConfigSheet,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: SakuColors.subtleSurface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: SakuColors.border),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.family_restroom_rounded,
                size: 20,
                color: SakuColors.ink,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Flexible(
                          child: Text(
                            'Mode Partner & Uang Saku Anak',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: SakuColors.ink,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (widget.access.isLockedByPro) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: SakuColors.rupi.withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text(
                              'PRO',
                              style: TextStyle(
                                color: SakuColors.ink,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Atur batas jajan mingguan anak atau pantau target pasangan',
                      style: TextStyle(
                        color: SakuColors.inkMuted,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: SakuColors.inkMuted,
              ),
            ],
          ),
        ),
      );
    }

    final isParent = _config.mode == SharedWalletCollabMode.parentChild;
    final spent = isParent ? weekSpent : monthSpent;
    final limit = isParent
        ? _config.weeklyAllowanceLimit
        : _config.monthlyPartnerLimit;
    final ratio = limit > 0 ? (spent / limit).clamp(0.0, 1.5) : 0.0;
    final overLimit = limit > 0 && spent > limit;
    final warning = limit > 0 && ratio >= 0.8;

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: SakuColors.subtleSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: overLimit
              ? const Color(0xFFD64545)
              : SakuColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: SakuColors.rupi.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  isParent
                      ? 'UANG SAKU ANAK${_config.monitoredMemberName.isNotEmpty ? " · ${_config.monitoredMemberName.toUpperCase()}" : ""}'
                      : 'MODE PARTNER (OPT-IN)',
                  style: const TextStyle(
                    color: SakuColors.ink,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: _openConfigSheet,
                child: const Text(
                  'Ubah',
                  style: TextStyle(
                    color: SakuColors.inkSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            isParent
                ? 'Terpakai 7 hari terakhir: ${SakuFormatters.rupiah(spent)}'
                : 'Pengeluaran bersama bulan ini: ${SakuFormatters.rupiah(spent)}',
            style: const TextStyle(
              color: SakuColors.ink,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (limit > 0) ...[
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: ratio.clamp(0.0, 1.0),
                minHeight: 7,
                backgroundColor: SakuColors.border,
                valueColor: AlwaysStoppedAnimation<Color>(
                  overLimit
                      ? const Color(0xFFD64545)
                      : warning
                      ? const Color(0xFFE09600)
                      : const Color(0xFF1D9258),
                ),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              overLimit
                  ? 'Melebihi batas ${SakuFormatters.rupiah(limit)} sebesar ${SakuFormatters.rupiah(spent - limit)}'
                  : 'Sisa kuota ${SakuFormatters.rupiah((limit - spent).clamp(0, limit))} dari ${SakuFormatters.rupiah(limit)}',
              style: TextStyle(
                color: overLimit
                    ? const Color(0xFFC62828)
                    : SakuColors.inkMuted,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (isParent) ...[
            const SizedBox(height: 10),
            PillButton(
              label: 'Isi Uang Saku',
              variant: PillButtonVariant.light,
              expand: true,
              onPressed: widget.onTopUpAllowance,
            ),
          ],
        ],
      ),
    );
  }
}
