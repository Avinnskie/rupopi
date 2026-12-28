import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';

/// Satu baris pengaturan di dalam `FormGroup`: ikon, nama, dan nilainya yang
/// sekarang di kanan. Nilainya turun ke bawah nama kalau tidak muat.
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.icon,
    required this.title,
    this.value,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? value;

  /// Kosong berarti hanya keterangan.
  final VoidCallback? onTap;

  static const _titleStyle = TextStyle(
    color: SakuColors.ink,
    fontSize: 14.5,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.1,
  );
  static const _valueStyle = TextStyle(
    color: SakuColors.inkMuted,
    fontSize: 13.5,
    fontWeight: FontWeight.w500,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  @override
  Widget build(BuildContext context) {
    final hasValue = value?.isNotEmpty ?? false;
    return Semantics(
      button: onTap != null,
      label: hasValue ? '$title, $value' : title,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            child: Row(
              children: [
                Icon(icon, size: 20, color: SakuColors.inkSecondary),
                const SizedBox(width: 14),
                Expanded(
                  child: hasValue
                      ? LayoutBuilder(builder: _titleAndValue)
                      : _title,
                ),
                if (onTap != null) ...[
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: SakuColors.inkMuted,
                  ),
                ] else
                  const SizedBox(width: 4),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget get _title => Text(
    title,
    maxLines: 2,
    overflow: TextOverflow.ellipsis,
    style: _titleStyle,
  );

  Widget get _value => Text(
    value!,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: _valueStyle,
  );

  Widget _titleAndValue(BuildContext context, BoxConstraints constraints) {
    const gap = 12.0;
    final needed =
        _widthOf(context, title, _titleStyle) +
        _widthOf(context, value!, _valueStyle) +
        gap;
    if (needed > constraints.maxWidth) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [_title, const SizedBox(height: 2), _value],
      );
    }
    return Row(
      children: [
        Expanded(child: _title),
        const SizedBox(width: gap),
        _value,
      ],
    );
  }

  static double _widthOf(BuildContext context, String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width.ceilToDouble();
  }
}
