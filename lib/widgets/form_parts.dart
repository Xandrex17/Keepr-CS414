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
    fillColor: colors.formFieldColor,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide.none,
    ),
  );
}

InputDecorationTheme dropdownTheme(AppColors colors) => InputDecorationTheme(
  filled: true,
  fillColor: colors.formFieldColor,
  isDense: true,
  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide.none,
  ),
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

/// A label with a fixed width beside a field, so every field lines up.
class LabeledRow extends StatelessWidget {
  const LabeledRow(this.label, this.child, {super.key, this.labelWidth = 78});

  final String label;
  final Widget child;
  final double labelWidth;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: labelWidth,
          child: Padding(
            padding: const EdgeInsets.only(top: 11),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: context.appColors.primaryTextColor,
              ),
            ),
          ),
        ),
        Expanded(child: child),
      ],
    );
  }
}
