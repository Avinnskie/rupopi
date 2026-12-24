import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';

class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.controller,
    required this.label,
    this.focusNode,
    this.hint,
    this.prefixIcon,
    this.suffixIcon,
    this.errorText,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.inputFormatters,
    this.isCurrency = false,
    this.allowNegativeCurrency = false,
    this.obscureText = false,
    this.enabled = true,
    this.onDark = false,
    this.maxLines = 1,
    this.onChanged,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final FocusNode? focusNode;
  final String? hint;
  final IconData? prefixIcon;
  final Widget? suffixIcon;
  final String? errorText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final List<TextInputFormatter>? inputFormatters;
  final bool isCurrency;
  final bool allowNegativeCurrency;
  final bool obscureText;
  final bool enabled;
  final bool onDark;
  final int maxLines;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final textColor =
        onDark ? SakuColors.textOnDarkPrimary : SakuColors.textOnLightPrimary;
    final mutedColor =
        onDark ? SakuColors.textOnDarkMuted : SakuColors.textOnLightMuted;
    final fillColor =
        onDark ? SakuColors.darkSurfaceElevated : SakuColors.lightSoftSurface;

    final effectiveKeyboardType = keyboardType ??
        (isCurrency
            ? TextInputType.numberWithOptions(
                signed: allowNegativeCurrency,
                decimal: false,
              )
            : null);

    final effectiveFormatters = <TextInputFormatter>[
      if (isCurrency)
        RupiahInputFormatter(allowNegative: allowNegativeCurrency),
      ...?inputFormatters,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: mutedColor,
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          focusNode: focusNode,
          enabled: enabled,
          keyboardType: effectiveKeyboardType,
          textInputAction: textInputAction,
          autofillHints: autofillHints,
          inputFormatters:
              effectiveFormatters.isEmpty ? null : effectiveFormatters,
          obscureText: obscureText,
          maxLines: maxLines,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          style: TextStyle(
            color: textColor,
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
            fontFeatures:
                isCurrency ? const [FontFeature.tabularFigures()] : null,
          ),
          decoration: InputDecoration(
            hintText: hint,
            errorText: errorText,
            errorMaxLines: 2,
            hintStyle: TextStyle(
              color: mutedColor.withValues(alpha: 0.7),
              fontWeight: FontWeight.w400,
            ),
            prefixIcon: prefixIcon != null
                ? Icon(prefixIcon, size: 18, color: mutedColor)
                : null,
            suffixIcon: suffixIcon,
            filled: true,
            fillColor: fillColor,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(
                color: onDark ? SakuColors.cardMint : SakuColors.textOnLightPrimary,
                width: 1.5,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(
                color: SakuColors.danger,
                width: 1.3,
              ),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(
                color: SakuColors.danger,
                width: 1.5,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
