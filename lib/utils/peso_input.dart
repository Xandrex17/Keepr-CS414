import 'package:flutter/services.dart';

/// Literal peso entry; fractional digits are optional, never inferred.
class PesoInputFormatter extends TextInputFormatter {
  const PesoInputFormatter();

  static final _pattern = RegExp(r'^\d{0,9}(?:\.\d{0,2})?$');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) => _pattern.hasMatch(newValue.text) ? newValue : oldValue;
}

int pesoInputToCents(String text) {
  if (!PesoInputFormatter._pattern.hasMatch(text)) return 0;
  final parts = text.split('.');
  final whole = int.tryParse(parts.first) ?? 0;
  final fraction = parts.length == 2 ? parts[1].padRight(2, '0') : '00';
  return whole * 100 + (int.tryParse(fraction) ?? 0);
}

String centsToPesoInput(int cents) {
  final whole = cents ~/ 100;
  final fraction = cents % 100;
  return fraction == 0
      ? '$whole'
      : '$whole.${fraction.toString().padLeft(2, '0')}';
}
