import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keepr/utils/peso_input.dart';

void main() {
  test('literal pesos convert exactly without floating point rounding', () {
    for (final entry in {
      '100': 10000,
      '120.10': 12010,
      '100.00': 10000,
      '0.01': 1,
      '.5': 50,
      '100.': 10000,
      '': 0,
      '999999999.99': 99999999999,
    }.entries) {
      expect(pesoInputToCents(entry.key), entry.value);
    }
    expect(centsToPesoInput(10000), '100');
    expect(centsToPesoInput(12010), '120.10');
    expect(centsToPesoInput(1), '0.01');
  });

  test(
    'formatter preserves edits and rejects malformed or excessive precision',
    () {
      const formatter = PesoInputFormatter();
      const old = TextEditingValue(
        text: '120.1',
        selection: TextSelection.collapsed(offset: 3),
      );
      for (final text in ['120.10', '120.', '120', '', '.']) {
        final edited = TextEditingValue(
          text: text,
          selection: const TextSelection.collapsed(offset: 1),
        );
        expect(formatter.formatEditUpdate(old, edited), edited);
      }
      for (final text in [
        '120.100',
        '-100',
        '1.2.3',
        'abc',
        '1000000000',
        '1,000',
      ]) {
        expect(
          formatter.formatEditUpdate(old, TextEditingValue(text: text)),
          old,
        );
      }
    },
  );
}
