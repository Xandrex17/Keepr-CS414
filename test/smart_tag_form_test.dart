import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keepr/models/tx.dart';
import 'package:keepr/models/wallet.dart';
import 'package:keepr/services/keepr_intelligence_service.dart';
import 'package:keepr/theme/app_theme.dart';
import 'package:keepr/utils/category_tags.dart';
import 'package:keepr/widgets/expense_row.dart';
import 'package:keepr/widgets/transaction_form.dart';

AiPredictionResult suggestion() => const AiPredictionResult(
  category: 'Food',
  action: PredictionAction.suggest,
  confidence: 0.93,
  isAnomaly: false,
  alert: null,
  deploymentEnabled: true,
  anomalyDetectionEnabled: false,
  releaseStage: 'smart_tag',
  requiresConfirmation: true,
  confidenceKind: 'model_score',
);

class StubService extends KeeprIntelligenceService {
  StubService(this.reply);
  final Future<AiPredictionResult?> Function() reply;
  int calls = 0;
  String? walletType;
  @override
  Future<AiPredictionResult?> analyzeTransaction({
    required String name,
    required int amountCents,
    required String walletType,
    String? selectedCategory,
    List<int>? historyAmountCents,
    int? allowanceCents,
  }) async {
    calls++;
    this.walletType = walletType;
    return reply();
  }
}

Future<void> openForm(
  WidgetTester tester,
  StubService service, {
  Tx? existing,
  void Function(TxInput?)? onResult,
}) async {
  await tester.binding.setSurfaceSize(const Size(390, 844));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              final result = await Navigator.of(context).push<TxInput>(
                MaterialPageRoute(
                  builder: (_) => TransactionForm(
                    wallets: [
                      Wallet(
                        id: 1,
                        name: 'Group wallet',
                        icon: 'wallet',
                        isGroup: true,
                      ),
                    ],
                    initialWalletId: 1,
                    existing: existing,
                    intelligenceService: service,
                  ),
                ),
              );
              onResult?.call(result);
            },
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
}

Future<void> fill(WidgetTester tester, {String name = 'Jollibee lunch'}) async {
  await tester.enterText(find.byKey(const ValueKey('transaction-name')), name);
  final amount = find.byKey(const ValueKey('transaction-amount'));
  await tester.ensureVisible(amount);
  await tester.enterText(amount, '15000');
  await tester.pump();
}

void main() {
  test(
    'prefix helpers remove repeated tags and preserve only the chosen category',
    () {
      expect(categoryFromName('[Food] Lunch'), 'Food');
      expect(
        nameWithCategory('[Food] [Transport] Taxi', 'Transport'),
        '[Transport] Taxi',
      );
      expect(stripCategoryTags('[Food] [Food] Lunch'), 'Lunch');
      expect(nameWithCategory('Lunch', null), 'Lunch');
    },
  );

  testWidgets(
    'explicit tap fetches, confirmation applies and save persists one prefix',
    (tester) async {
      final service = StubService(() async => suggestion());
      TxInput? saved;
      await openForm(tester, service, onResult: (v) => saved = v);
      await fill(tester);
      expect(service.calls, 0);
      await tapVisible(tester, find.byKey(const ValueKey('smart-tag-button')));
      await tester.pumpAndSettle();
      expect(service.calls, 1);
      expect(service.walletType, 'group');
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('transaction-name')),
            )
            .controller!
            .text,
        'Jollibee lunch',
      );
      await tapVisible(
        tester,
        find.byKey(const ValueKey('smart-tag-suggestion')),
      );
      await tapVisible(tester, find.byKey(const ValueKey('transaction-save')));
      await tester.pumpAndSettle();
      expect(saved?.name, '[Food] Jollibee lunch');
      expect(saved?.amount, 15000);
    },
  );

  testWidgets(
    'manual category preserves custom name and prevents AI override',
    (tester) async {
      final service = StubService(() async => suggestion());
      TxInput? saved;
      await openForm(tester, service, onResult: (v) => saved = v);
      await fill(tester);
      await tapVisible(
        tester,
        find.byKey(const ValueKey('category-Transport')),
      );
      expect(
        tester
            .widget<TextButton>(find.byKey(const ValueKey('smart-tag-button')))
            .onPressed,
        isNull,
      );
      await tapVisible(tester, find.byKey(const ValueKey('transaction-save')));
      await tester.pumpAndSettle();
      expect(service.calls, 0);
      expect(saved?.name, '[Transport] Jollibee lunch');
    },
  );

  testWidgets('late response is discarded after description changes', (
    tester,
  ) async {
    final pending = Completer<AiPredictionResult?>();
    final service = StubService(() => pending.future);
    await openForm(tester, service);
    await fill(tester);
    await tapVisible(tester, find.byKey(const ValueKey('smart-tag-button')));
    await tester.ensureVisible(find.byKey(const ValueKey('transaction-name')));
    await tester.enterText(
      find.byKey(const ValueKey('transaction-name')),
      'Taxi fare',
    );
    pending.complete(suggestion());
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('smart-tag-suggestion')), findsNothing);
  });

  testWidgets('unavailable API does not block an uncategorized save', (
    tester,
  ) async {
    final service = StubService(() async => null);
    TxInput? saved;
    await openForm(tester, service, onResult: (v) => saved = v);
    await fill(tester);
    await tapVisible(tester, find.byKey(const ValueKey('smart-tag-button')));
    await tester.pumpAndSettle();
    expect(
      find.text('Smart Tag unavailable. Choose a category or save normally.'),
      findsOneWidget,
    );
    await tapVisible(tester, find.byKey(const ValueKey('transaction-save')));
    await tester.pumpAndSettle();
    expect(saved?.name, 'Jollibee lunch');
  });

  testWidgets(
    'editing strips repeated tags and changing category replaces them',
    (tester) async {
      TxInput? saved;
      await openForm(
        tester,
        StubService(() async => suggestion()),
        onResult: (v) => saved = v,
        existing: Tx(
          id: 1,
          walletId: 1,
          name: '[Food] [Food] Lunch',
          amount: 100,
          type: TxType.expense,
          createdAt: DateTime(2026),
        ),
      );
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('transaction-name')),
            )
            .controller!
            .text,
        'Lunch',
      );
      await tapVisible(
        tester,
        find.byKey(const ValueKey('category-Transport')),
      );
      await tapVisible(tester, find.byKey(const ValueKey('transaction-save')));
      await tester.pumpAndSettle();
      expect(saved?.name, '[Transport] Lunch');
    },
  );

  testWidgets(
    'income has no Smart Tag and description input is limited to 60 characters',
    (tester) async {
      await openForm(
        tester,
        StubService(() async => suggestion()),
        existing: Tx(
          id: 1,
          walletId: 1,
          name: 'Salary',
          amount: 100,
          type: TxType.income,
          createdAt: DateTime(2026),
        ),
      );
      expect(find.byKey(const ValueKey('smart-tag-button')), findsNothing);
      await tester.enterText(
        find.byKey(const ValueKey('transaction-name')),
        'a' * 80,
      );
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('transaction-name')),
            )
            .controller!
            .text
            .length,
        60,
      );
    },
  );

  testWidgets('long prefixed transaction rows fit narrow screens', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ExpenseRow(
            tx: Tx(
              id: 1,
              walletId: 1,
              name: '[Utilities & Housing] ${'x' * 60}',
              amount: 12345678900,
              type: TxType.expense,
              createdAt: DateTime(2026),
            ),
          ),
        ),
      ),
    );
  });
}
