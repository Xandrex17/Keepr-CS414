import 'package:flutter/material.dart';
import 'package:keepr/theme/app_theme.dart';

InputDecoration pillDecoration({
  required AppColors colors,
  String? hint,
  Widget? prefixIcon,
  Widget? suffixIcon,
}) {
  return InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(color: Colors.black54),
    prefixIcon: prefixIcon,
    prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
    suffixIcon: suffixIcon,
    filled: true,
    fillColor: colors.surfaceColor,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    border: _outline(colors.dividerColor),
    enabledBorder: _outline(colors.dividerColor),
    focusedBorder: _outline(colors.primaryColor, width: 1.6),
    errorBorder: _outline(colors.errorColor),
    focusedErrorBorder: _outline(colors.errorColor, width: 1.6),
  );
}

OutlineInputBorder _outline(Color color, {double width = 1}) =>
    OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: color, width: width),
    );

InputDecorationTheme dropdownTheme(AppColors colors) => InputDecorationTheme(
  filled: true,
  fillColor: colors.surfaceColor,
  isDense: true,
  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
  border: _outline(colors.dividerColor),
  enabledBorder: _outline(colors.dividerColor),
  focusedBorder: _outline(colors.primaryColor, width: 1.6),
);

MenuStyle dropdownMenuStyle(AppColors colors) => MenuStyle(
  backgroundColor: WidgetStatePropertyAll(colors.surfaceColor),
  surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
  shape: WidgetStatePropertyAll(
    RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
  ),
);

ButtonStyle dropdownEntryStyle(AppColors colors) => ButtonStyle(
  foregroundColor: WidgetStatePropertyAll(colors.primaryTextColor),
);

/// A small uppercase label above its field ("Wallet:" shows as WALLET).
/// [labelWidth] is kept for callers; labels now sit above the field.
class LabeledRow extends StatelessWidget {
  const LabeledRow(this.label, this.child, {super.key, this.labelWidth = 78});

  final String label;
  final Widget child;
  final double labelWidth;

  @override
  Widget build(BuildContext context) {
    final text = label.trim().replaceAll(RegExp(r':$'), '');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 6),
          child: Text(
            text.toUpperCase(),
            style: TextStyle(
              fontSize: 11,
              letterSpacing: 1.1,
              fontWeight: FontWeight.w700,
              color: context.appColors.secondaryTextColor,
            ),
          ),
        ),
        child,
      ],
    );
  }
}
