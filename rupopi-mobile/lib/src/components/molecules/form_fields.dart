import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart'
    show OverflowBoxFit, RenderAbstractViewport;
import 'package:flutter/services.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';

import '../../data/category_catalog.dart';
import '../../data/wallet_model.dart';
import '../atoms/category_avatar.dart';

/// Label kecil di atas satu kelompok isian.
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key, this.trailing});

  final String text;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 2, bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: SakuColors.inkSecondary,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (trailing != null)
            Text(
              trailing!,
              style: const TextStyle(
                color: SakuColors.inkMuted,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
    );
  }
}

/// Pilihan cepat di bawah nominal. Tanpa [label], angkanya yang ditulis.
typedef AmountPreset = ({String? label, double value});

/// Isian nominal besar di tengah halaman, dengan pilihan cepat di bawahnya.
class AmountField extends StatelessWidget {
  const AmountField({
    super.key,
    required this.controller,
    required this.label,
    this.onChanged,
    this.errorText,
    this.helper,
    this.presets = const [],
    this.allowNegative = false,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final String label;
  final VoidCallback? onChanged;
  final String? errorText;
  final String? helper;
  final List<AmountPreset> presets;
  final bool allowNegative;
  final bool autofocus;

  void _applyPreset(double value) {
    HapticFeedback.selectionClick();
    final text = SakuFormatters.formatPlainNumber(value);
    controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    onChanged?.call();
  }

  /// Mengecilkan angka panjang sampai muat. Isian yang bergulir ke samping akan
  /// menyembunyikan angka depannya, dan nominalnya jadi terbaca salah.
  TextStyle _fittedStyle(BuildContext context, double maxWidth) {
    double widthOf(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: DefaultTextStyle.of(context).style.merge(style),
        ),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    // Sisakan jarak dari "Rp" dan tempat untuk kursor.
    final available = maxWidth - widthOf('Rp', _currencyStyle) - 7 - 8;
    final width = widthOf(controller.text, _amountStyle);
    if (width <= available || available <= 0) return _amountStyle;
    return _amountStyle.copyWith(
      fontSize: _amountStyle.fontSize! * available / width,
    );
  }

  Widget _amountRow(TextStyle style) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        const Text('Rp', style: _currencyStyle),
        const SizedBox(width: 7),
        Flexible(
          child: IntrinsicWidth(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 34),
              child: TextField(
                controller: controller,
                autofocus: autofocus,
                keyboardType: TextInputType.numberWithOptions(
                  signed: allowNegative,
                  decimal: false,
                ),
                inputFormatters: [
                  RupiahInputFormatter(allowNegative: allowNegative),
                ],
                onChanged: (_) => onChanged?.call(),
                cursorColor: SakuColors.rupiDeep,
                style: style,
                decoration: InputDecoration(
                  hintText: '0',
                  hintStyle: style.copyWith(
                    color: SakuColors.inkMuted.withValues(alpha: 0.42),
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final current = SakuFormatters.parseRupiahInput(controller.text);
    final note = errorText ?? helper;
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            color: SakuColors.inkMuted,
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        LayoutBuilder(
          builder: (context, constraints) =>
              _amountRow(_fittedStyle(context, constraints.maxWidth)),
        ),
        if (note != null) ...[
          const SizedBox(height: 6),
          Text(
            note,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: errorText != null
                  ? SakuColors.danger
                  : SakuColors.inkMuted,
              fontSize: 13,
              fontWeight: errorText != null ? FontWeight.w700 : FontWeight.w500,
              height: 1.4,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
        if (presets.isNotEmpty) ...[
          const SizedBox(height: 16),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (i, preset) in presets.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  ChoicePill(
                    label:
                        preset.label ?? SakuFormatters.axisRupiah(preset.value),
                    selected: current.round() == preset.value.round(),
                    onTap: () => _applyPreset(preset.value),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  static const _currencyStyle = TextStyle(
    color: SakuColors.inkMuted,
    fontSize: 20,
    fontWeight: FontWeight.w700,
  );

  static const _amountStyle = TextStyle(
    color: SakuColors.ink,
    fontSize: 42,
    fontWeight: FontWeight.w800,
    letterSpacing: -1.4,
    height: 1.15,
    fontFeatures: [FontFeature.tabularFigures()],
  );
}

/// Kartu bergaris tipis yang menampung beberapa baris isian.
class FormGroup extends StatelessWidget {
  const FormGroup({super.key, required this.children, this.indent = 50});

  final List<Widget> children;
  final double indent;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: SakuColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: SakuColors.border),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          children: [
            for (final (i, child) in children.indexed) ...[
              if (i > 0)
                Divider(height: 1, indent: indent, color: SakuColors.border),
              child,
            ],
          ],
        ),
      ),
    );
  }
}

/// Satu baris isian: ikon, label kecil, lalu isinya.
class FormFieldRow extends StatelessWidget {
  const FormFieldRow({
    super.key,
    required this.icon,
    required this.label,
    required this.child,
    this.trailing,
    this.errorText,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final Widget child;
  final Widget? trailing;
  final String? errorText;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = Padding(
      padding: const EdgeInsets.fromLTRB(16, 13, 12, 13),
      child: Row(
        children: [
          Icon(
            icon,
            size: 19,
            color: errorText != null ? SakuColors.danger : SakuColors.inkMuted,
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: SakuColors.inkMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                child,
                if (errorText != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    errorText!,
                    style: const TextStyle(
                      color: SakuColors.danger,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      ),
    );
    return onTap == null ? row : InkWell(onTap: onTap, child: row);
  }
}

/// Baris isian teks di dalam [FormGroup].
class FormTextRow extends StatelessWidget {
  const FormTextRow({
    super.key,
    required this.icon,
    required this.label,
    required this.controller,
    this.hint,
    this.errorText,
    this.onChanged,
    this.isCurrency = false,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.sentences,
    this.trailing,
    this.maxLines = 1,
    this.autofocus = false,
  });

  final IconData icon;
  final String label;
  final TextEditingController controller;
  final String? hint;
  final String? errorText;
  final VoidCallback? onChanged;
  final bool isCurrency;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final Widget? trailing;
  final int maxLines;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final field = TextField(
      controller: controller,
      autofocus: autofocus,
      onChanged: (_) => onChanged?.call(),
      minLines: 1,
      maxLines: maxLines,
      keyboardType: isCurrency
          ? const TextInputType.numberWithOptions(decimal: false)
          : keyboardType,
      textCapitalization: isCurrency
          ? TextCapitalization.none
          : textCapitalization,
      inputFormatters: isCurrency ? const [RupiahInputFormatter()] : null,
      cursorColor: SakuColors.rupiDeep,
      style: const TextStyle(
        color: SakuColors.ink,
        fontSize: 15.5,
        fontWeight: FontWeight.w600,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(
          color: SakuColors.inkMuted.withValues(alpha: 0.8),
          fontSize: 15.5,
          fontWeight: FontWeight.w400,
        ),
        isDense: true,
        contentPadding: EdgeInsets.zero,
        border: InputBorder.none,
      ),
    );
    return FormFieldRow(
      icon: icon,
      label: label,
      errorText: errorText,
      trailing: trailing,
      child: isCurrency
          ? Row(
              children: [
                const Text(
                  'Rp ',
                  style: TextStyle(
                    color: SakuColors.inkMuted,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Expanded(child: field),
              ],
            )
          : field,
    );
  }
}

/// Baris yang membuka pemilih lain, misalnya tanggal.
class FormValueRow extends StatelessWidget {
  const FormValueRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
    this.trailing,
    this.isPlaceholder = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;
  final Widget? trailing;
  final bool isPlaceholder;

  @override
  Widget build(BuildContext context) {
    return FormFieldRow(
      icon: icon,
      label: label,
      onTap: onTap,
      trailing:
          trailing ??
          const Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: SakuColors.inkMuted,
          ),
      child: Text(
        value,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: isPlaceholder ? SakuColors.inkMuted : SakuColors.ink,
          fontSize: 15.5,
          fontWeight: isPlaceholder ? FontWeight.w400 : FontWeight.w600,
        ),
      ),
    );
  }
}

/// Baris sakelar dengan satu kalimat penjelas.
class FormSwitchRow extends StatelessWidget {
  const FormSwitchRow({
    super.key,
    this.icon,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData? icon;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 11, 10, 11),
        child: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 19, color: SakuColors.inkMuted),
              const SizedBox(width: 15),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: SakuColors.ink,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: const TextStyle(
                        color: SakuColors.inkMuted,
                        fontSize: 12.5,
                        height: 1.35,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Switch.adaptive(
              value: value,
              activeThumbColor: SakuColors.onRupi,
              activeTrackColor: SakuColors.rupi,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }
}

/// Baris ringkasan: label di kiri, nilainya di kanan.
class DetailRow extends StatelessWidget {
  const DetailRow({
    super.key,
    required this.label,
    required this.value,
    this.valueColor = SakuColors.ink,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _label),
            const SizedBox(width: 16),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: constraints.maxWidth * 0.62,
              ),
              child: _value,
            ),
          ],
        ),
      ),
    );
  }

  Widget get _label => Text(
    label,
    style: const TextStyle(
      color: SakuColors.inkMuted,
      fontSize: 14,
      fontWeight: FontWeight.w500,
      height: 1.35,
    ),
  );

  Widget get _value => Text(
    value,
    textAlign: TextAlign.right,
    style: TextStyle(
      color: valueColor,
      fontSize: 14,
      fontWeight: FontWeight.w700,
      height: 1.35,
      fontFeatures: const [FontFeature.tabularFigures()],
    ),
  );
}

/// Pil pilihan tunggal. Yang terpilih berwarna tinta.
class ChoicePill extends StatelessWidget {
  const ChoicePill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.dot,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? dot;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? SakuColors.inkFill : SakuColors.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? SakuColors.ink : SakuColors.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (dot != null) ...[
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
                ),
                const SizedBox(width: 7),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected ? Colors.white : SakuColors.ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Deretan dompet yang bisa digeser, lengkap dengan saldonya.
class WalletChoiceStrip extends StatelessWidget {
  const WalletChoiceStrip({
    super.key,
    required this.wallets,
    required this.selectedId,
    required this.onSelected,
    this.bleed = 20,
  });

  final List<WalletModel> wallets;
  final String? selectedId;
  final ValueChanged<String> onSelected;

  /// Jarak halaman yang ditembus supaya deretannya menyentuh tepi layar.
  final double bleed;

  @override
  Widget build(BuildContext context) {
    return EdgeStrip(
      bleed: bleed,
      initialIndex: wallets.indexWhere((w) => w.id == selectedId),
      children: [
        for (final wallet in wallets)
          _WalletChoice(
            wallet: wallet,
            selected: wallet.id == selectedId,
            onTap: () {
              HapticFeedback.selectionClick();
              onSelected(wallet.id);
            },
          ),
      ],
    );
  }
}

class _WalletChoice extends StatelessWidget {
  const _WalletChoice({
    required this.wallet,
    required this.selected,
    required this.onTap,
  });

  final WalletModel wallet;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          constraints: const BoxConstraints(minWidth: 128),
          padding: const EdgeInsets.fromLTRB(14, 11, 16, 12),
          decoration: BoxDecoration(
            color: selected ? SakuColors.rupiSoft : SakuColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? SakuColors.ink : SakuColors.border,
              width: selected ? 1.6 : 1,
              strokeAlign: BorderSide.strokeAlignInside,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (wallet.isShared)
                    const Icon(
                      Icons.groups_rounded,
                      size: 16,
                      color: SakuColors.ink,
                      semanticLabel: 'Dompet bersama',
                    )
                  else
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: wallet.theme.accentColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                  const SizedBox(width: 8),
                  Text(
                    wallet.name,
                    style: const TextStyle(
                      color: SakuColors.ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                wallet.isFrozen ? 'Dibekukan' : wallet.balanceLabel,
                style: const TextStyle(
                  color: SakuColors.inkSecondary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Deretan kategori bergambar yang bisa digeser.
class CategoryChoiceStrip extends StatelessWidget {
  const CategoryChoiceStrip({
    super.key,
    required this.categories,
    required this.selectedId,
    required this.onSelected,
    this.bleed = 20,
  });

  final List<FinanceCategory> categories;
  final String selectedId;
  final ValueChanged<String> onSelected;
  final double bleed;

  @override
  Widget build(BuildContext context) {
    return EdgeStrip(
      // Deretnya berganti saat jenis transaksinya berganti.
      key: ValueKey(categories.firstOrNull?.id),
      bleed: bleed,
      gap: 4,
      initialIndex: categories.indexWhere((c) => c.id == selectedId),
      children: [
        for (final category in categories)
          CategoryChoice(
            category: category,
            selected: category.id == selectedId,
            onTap: () {
              HapticFeedback.selectionClick();
              onSelected(category.id);
            },
          ),
      ],
    );
  }
}

/// Satu kategori: gambar karakternya dan nama dua baris di bawahnya.
class CategoryChoice extends StatelessWidget {
  const CategoryChoice({
    super.key,
    required this.category,
    required this.selected,
    required this.onTap,
    this.width = 78,
  });

  final FinanceCategory category;
  final bool selected;
  final VoidCallback onTap;
  final double width;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: width,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PictureChoiceFrame(
                selected: selected,
                child: CategoryAvatar(
                  icon: category.icon,
                  color: category.color,
                  assetPath: category.assetPath,
                  size: 46,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                category.label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                // Lebarnya tetap, jadi huruf yang terlalu besar akan memenggal
                // nama kategori di tengah kata.
                textScaler: MediaQuery.textScalerOf(
                  context,
                ).clamp(maxScaleFactor: 1.1),
                style: TextStyle(
                  color: selected ? SakuColors.ink : SakuColors.inkSecondary,
                  fontSize: 11.5,
                  height: 1.25,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                ),
              ),
              // Supaya ekor huruf "g" dan "y" di baris kedua tidak terpotong.
              const SizedBox(height: 4),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bingkai pilihan bergambar: garis tinta saat terpilih.
class PictureChoiceFrame extends StatelessWidget {
  const PictureChoiceFrame({
    super.key,
    required this.selected,
    required this.child,
  });

  final bool selected;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(19),
        border: Border.all(
          color: selected ? SakuColors.ink : Colors.transparent,
          width: 2,
        ),
      ),
      child: child,
    );
  }
}

/// Deretan mendatar yang menembus jarak halaman sampai tepi layar. Pilihan
/// awalnya langsung digeser ke tengah supaya tidak tersembunyi.
class EdgeStrip extends StatefulWidget {
  const EdgeStrip({
    super.key,
    required this.children,
    this.initialIndex = 0,
    this.bleed = 20,
    this.gap = 8,
  });

  final List<Widget> children;
  final int initialIndex;
  final double bleed;
  final double gap;

  @override
  State<EdgeStrip> createState() => _EdgeStripState();
}

class _EdgeStripState extends State<EdgeStrip> {
  final _controller = ScrollController();
  final _initialKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (widget.initialIndex <= 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _initialKey.currentContext?.findRenderObject();
      if (target == null || !_controller.hasClients) return;
      final offset = RenderAbstractViewport.of(
        target,
      ).getOffsetToReveal(target, 0.5);
      _controller.jumpTo(
        offset.offset.clamp(0.0, _controller.position.maxScrollExtent),
      );
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final content = SingleChildScrollView(
          controller: _controller,
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: widget.bleed),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, child) in widget.children.indexed) ...[
                  if (i > 0) SizedBox(width: widget.gap),
                  KeyedSubtree(
                    key: i == widget.initialIndex ? _initialKey : null,
                    child: child,
                  ),
                ],
              ],
            ),
          ),
        );
        if (!constraints.hasBoundedWidth) return content;
        final width = constraints.maxWidth + widget.bleed * 2;
        return OverflowBox(
          minWidth: width,
          maxWidth: width,
          fit: OverflowBoxFit.deferToChild,
          child: content,
        );
      },
    );
  }
}

/// Tanda pilihan tunggal di ujung baris.
class RadioMark extends StatelessWidget {
  const RadioMark({super.key, required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        color: selected ? SakuColors.inkFill : Colors.transparent,
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? SakuColors.ink : const AdaptiveColor(0xFFD9D3DC, 0xFF574E61),
          width: 1.6,
        ),
      ),
      child: selected
          ? const Icon(Icons.check_rounded, size: 14, color: SakuColors.rupi)
          : null,
    );
  }
}

/// Pilihan warna berbentuk lingkaran, dengan cincin tinta saat terpilih.
class ColorChoice extends StatelessWidget {
  const ColorChoice({
    super.key,
    required this.colors,
    required this.selected,
    required this.onTap,
  });

  /// Satu warna, atau dua warna untuk gradasi.
  final List<Color> colors;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 44,
          height: 44,
          margin: const EdgeInsets.only(right: 8),
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: selected ? SakuColors.ink : Colors.transparent,
              width: 2,
            ),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.length == 1 ? colors.first : null,
              gradient: colors.length > 1
                  ? LinearGradient(colors: colors)
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}
