import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';

import '../../data/wallet_model.dart';
import '../../data/wallet_preset.dart';
import '../../data/wallet_setup_draft.dart';
import '../atoms/index.dart';
import '../molecules/form_fields.dart';

/// Satu dompet yang saldonya bisa diisi.
class BalanceEntry {
  const BalanceEntry({
    required this.id,
    required this.name,
    required this.color,
    this.preset,
    this.balance,
  });

  factory BalanceEntry.draft(WalletDraft wallet) => BalanceEntry(
    id: wallet.id,
    name: wallet.name,
    color: wallet.preset.color,
    preset: wallet.preset,
    balance: wallet.balance,
  );

  final String id;
  final String name;
  final Color color;
  final WalletPreset? preset;

  /// Null berarti belum diisi, nol berarti memang kosong.
  final double? balance;
}

/// Saldo semua dompet dalam satu halaman, tanpa membuka satu per satu.
class WalletBalanceFields extends StatefulWidget {
  const WalletBalanceFields({
    super.key,
    required this.entries,
    required this.onChanged,
    this.onRename,
  });

  final List<BalanceEntry> entries;
  final void Function(String id, double? balance) onChanged;
  final void Function(String id)? onRename;

  @override
  State<WalletBalanceFields> createState() => _WalletBalanceFieldsState();
}

class _WalletBalanceFieldsState extends State<WalletBalanceFields> {
  final Map<String, TextEditingController> _texts = {};
  final Map<String, FocusNode> _focus = {};

  static double? _valueOf(String text) =>
      text.trim().isEmpty ? null : SakuFormatters.parseRupiahInput(text);

  static String _textOf(double? balance) =>
      balance == null ? '' : SakuFormatters.formatPlainNumber(balance);

  TextEditingController _textFor(BalanceEntry entry) {
    final text = _texts.putIfAbsent(
      entry.id,
      () => TextEditingController(text: _textOf(entry.balance)),
    );
    // Diisi dari tempat lain, misalnya hasil membaca screenshot.
    if (_valueOf(text.text) != entry.balance) {
      final next = _textOf(entry.balance);
      text.value = TextEditingValue(
        text: next,
        selection: TextSelection.collapsed(offset: next.length),
      );
    }
    return text;
  }

  @override
  void dispose() {
    for (final text in _texts.values) {
      text.dispose();
    }
    for (final node in _focus.values) {
      node.dispose();
    }
    super.dispose();
  }

  void _focusAfter(int index) {
    final next = index + 1;
    next < widget.entries.length
        ? _focus[widget.entries[next].id]?.requestFocus()
        : FocusManager.instance.primaryFocus?.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    return FormGroup(
      indent: 68,
      children: [
        for (final (i, entry) in widget.entries.indexed)
          _BalanceRow(
            key: ValueKey(entry.id),
            entry: entry,
            controller: _textFor(entry),
            focusNode: _focus.putIfAbsent(entry.id, FocusNode.new),
            isLast: i == widget.entries.length - 1,
            onChanged: (text) => widget.onChanged(entry.id, _valueOf(text)),
            onDone: () => _focusAfter(i),
            onRename: widget.onRename == null
                ? null
                : () => widget.onRename!(entry.id),
          ),
      ],
    );
  }
}

class _BalanceRow extends StatelessWidget {
  const _BalanceRow({
    super.key,
    required this.entry,
    required this.controller,
    required this.focusNode,
    required this.isLast,
    required this.onChanged,
    required this.onDone,
    this.onRename,
  });

  final BalanceEntry entry;
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isLast;
  final ValueChanged<String> onChanged;
  final VoidCallback onDone;
  final VoidCallback? onRename;

  @override
  Widget build(BuildContext context) {
    final isFilled = entry.balance != null;
    const amountStyle = TextStyle(
      color: SakuColors.ink,
      fontSize: 19,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.4,
      fontFeatures: [FontFeature.tabularFigures()],
    );
    final name = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            entry.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: SakuColors.inkSecondary,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (onRename != null) ...[
          const SizedBox(width: 6),
          const Icon(Icons.edit_outlined, size: 14, color: SakuColors.inkMuted),
        ],
      ],
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: focusNode.requestFocus,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
        child: Row(
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: WalletBuddy(
                color: entry.color,
                size: 40,
                isAwake: isFilled,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (onRename == null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: name,
                    )
                  else
                    Semantics(
                      button: true,
                      label: 'Ganti nama ${entry.name}',
                      excludeSemantics: true,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: onRename,
                        child: SizedBox(
                          height: 38,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            widthFactor: 1,
                            child: name,
                          ),
                        ),
                      ),
                    ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      if (isFilled)
                        const Text(
                          'Rp ',
                          style: TextStyle(
                            color: SakuColors.inkMuted,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      Expanded(
                        child: Semantics(
                          label: 'Saldo ${entry.name}',
                          child: TextField(
                            controller: controller,
                            focusNode: focusNode,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: false,
                            ),
                            textInputAction: isLast
                                ? TextInputAction.done
                                : TextInputAction.next,
                            inputFormatters: const [RupiahInputFormatter()],
                            onChanged: onChanged,
                            onEditingComplete: onDone,
                            cursorColor: SakuColors.rupiDeep,
                            scrollPadding: const EdgeInsets.only(
                              top: 80,
                              bottom: 90,
                            ),
                            style: amountStyle,
                            decoration: const InputDecoration(
                              hintText: WalletModel.unfilledLabel,
                              hintStyle: TextStyle(
                                color: SakuColors.inkMuted,
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                letterSpacing: 0,
                              ),
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(vertical: 4),
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (isFilled)
              const Padding(
                padding: EdgeInsets.only(left: 8, top: 8),
                child: Icon(
                  Icons.check_circle_rounded,
                  size: 20,
                  color: SakuColors.positiveBright,
                  semanticLabel: 'Sudah diisi',
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Jumlah saldo yang sudah diketahui, selalu terlihat di atas tombol.
class KnownBalanceTotal extends StatelessWidget {
  const KnownBalanceTotal({super.key, required this.entries});

  final List<BalanceEntry> entries;

  @override
  Widget build(BuildContext context) {
    final filled = entries.where((e) => e.balance != null);
    final total = filled.fold(0.0, (sum, e) => sum + e.balance!);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Total yang sudah diisi',
                style: TextStyle(
                  color: SakuColors.inkMuted,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  filled.isEmpty
                      ? WalletModel.unfilledLabel
                      : SakuFormatters.rupiah(total),
                  style: const TextStyle(
                    color: SakuColors.ink,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(
            '${filled.length} dari ${entries.length} dompet',
            style: const TextStyle(
              color: SakuColors.inkSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
