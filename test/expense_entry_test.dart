import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keepr/models/tx.dart';
import 'package:keepr/theme/app_theme.dart';
import 'package:keepr/widgets/expense_row.dart';
import 'package:keepr/widgets/transaction_form.dart';

import 'smart_tag_form_test.dart' show StubService, openForm, tapVisible;

void main() {
  for (final entry in {
    '100': 10000,
    '120.10': 12010,
    '100.00': 10000,
  }.entries) {
    testWidgets('typing ${entry.key} saves ${entry.value} centavos', (
      tester,
    ) async {
      TxInput? saved;
      await openForm(
        tester,
        StubService(() async => null),
        onResult: (v) => saved = v,
      );
      await tester.enterText(
        find.byKey(const ValueKey('transaction-name')),
        'Lunch',
      );
      final amount = find.byKey(const ValueKey('transaction-amount'));
      await tester.ensureVisible(amount);
      await tester.enterText(amount, entry.key);
      expect(tester.widget<TextFormField>(amount).controller!.text, entry.key);
      await tapVisible(tester, find.byKey(const ValueKey('transaction-save')));
      await tester.pumpAndSettle();
      expect(saved?.amount, entry.value);
    });
  }

  testWidgets('editing an existing decimal amount preserves its centavos', (
    tester,
  ) async {
    TxInput? saved;
    await openForm(
      tester,
      StubService(() async => null),
      existing: Tx(
        id: 1,
        walletId: 1,
        name: '[Food] Lunch',
        amount: 12010,
        type: TxType.expense,
        createdAt: DateTime(2026),
      ),
      onResult: (v) => saved = v,
    );
    expect(
      tester
          .widget<TextFormField>(
            find.byKey(const ValueKey('transaction-amount')),
          )
          .controller!
          .text,
      '120.10',
    );
    await tapVisible(tester, find.byKey(const ValueKey('transaction-save')));
    await tester.pumpAndSettle();
    expect(saved?.amount, 12010);
    expect(saved?.name, '[Food] Lunch');
  });

  testWidgets(
    'home expense row shows description, Expenses, then confirmed category',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: ExpenseRow(
              tx: Tx(
                id: 1,
                walletId: 1,
                name: '[Food] Jollibee lunch',
                amount: 12010,
                type: TxType.expense,
                createdAt: DateTime(2026),
              ),
            ),
          ),
        ),
      );
      expect(find.text('Jollibee lunch'), findsOneWidget);
      expect(find.text('[Food] Jollibee lunch'), findsNothing);
      expect(find.text('Expenses'), findsOneWidget);
      expect(find.text('Food'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Food')).dy,
        greaterThan(tester.getTopLeft(find.text('Expenses')).dy),
      );
    },
  );
}
