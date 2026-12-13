import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keepr/models/tx.dart';
import 'package:keepr/models/wallet.dart';
import 'package:keepr/services/category_memory.dart';
import 'package:keepr/services/keepr_intelligence_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:keepr/theme/app_theme.dart';
import 'package:keepr/widgets/transaction_form.dart';

import 'smart_tag_form_test.dart'
    show StubService, openForm, fill, tapVisible, suggestion;

const alert = 'Amount PHP 900 is above your usual Food upper range (PHP 250).';
AiPredictionResult checked({bool unusual = true}) => AiPredictionResult(
  category: 'Food',
  action: PredictionAction.manual,
  confidence: 1,
  isAnomaly: unusual,
  alert: unusual ? alert : null,
  deploymentEnabled: true,
  anomalyDetectionEnabled: true,
  releaseStage: 'smart_tag',
  requiresConfirmation: true,
  confidenceKind: 'manual_choice',
);

Tx entry(
  int id, {
  int wallet = 1,
  String category = 'Food',
  TxType type = TxType.expense,
  DateTime? date,
}) => Tx(
  id: id,
  walletId: wallet,
  name: '[$category] Past expense',
  amount: 10000 + id,
  type: type,
  createdAt: date ?? DateTime(2025, 1, id),
);
List<Tx> history([int count = 5]) => [
  for (var i = 1; i <= count; i++) entry(i),
];
Future<void> chooseFood(WidgetTester tester) async {
  await tapVisible(tester, find.byKey(const ValueKey('category-Food')));
}

/// Five earlier PHP 150 expenses in [category], wallet 1.
List<Tx> usual(String category, {int firstId = 1}) => [
  for (var i = 0; i < 5; i++)
    Tx(
      id: firstId + i,
      walletId: 1,
      name: '[$category] Usual',
      amount: 15000,
      type: TxType.expense,
      createdAt: DateTime(2025, 1, 1 + i),
    ),
];

Future<void> fillDinner900(WidgetTester tester) async {
  await tester.enterText(
    find.byKey(const ValueKey('transaction-name')),
    'Dinner',
  );
  final amount = find.byKey(const ValueKey('transaction-amount'));
  await tester.ensureVisible(amount);
  await tester.enterText(amount, '900');
  await tester.pump();
}

void main() {
  testWidgets(
    'clearing confirmed category removes warning and enables Smart Tag again',
    (tester) async {
      final service = StubService(() async => checked());
      await openForm(tester, service, transactions: history());
      await fill(tester);
      await chooseFood(tester);
      await tester.pump(const Duration(milliseconds: 501));
      await tester.pump();
      expect(find.text(alert), findsOneWidget);
      await tapVisible(tester, find.byType(InputChip));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byKey(const ValueKey('spending-notice')), findsNothing);
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const ValueKey('smart-tag-button')),
            )
            .onPressed,
        isNotNull,
      );
      expect(service.calls, 1);
    },
  );

  testWidgets(
    'wallet switch clears pending check without mixing wallet history',
    (tester) async {
      final pending = Completer<AiPredictionResult?>();
      final service = StubService(() => pending.future);
      await openForm(
        tester,
        service,
        transactions: history(),
        wallets: [
          Wallet(id: 1, name: 'First wallet', icon: 'wallet', isGroup: false),
          Wallet(id: 2, name: 'Second wallet', icon: 'wallet', isGroup: true),
        ],
      );
      await fill(tester);
      await chooseFood(tester);
      await tester.pump(const Duration(milliseconds: 501));
      final dropdown = find.byType(DropdownMenu<int>);
      await tester.ensureVisible(dropdown);
      await tester.tap(dropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Second wallet').last);
      await tester.pumpAndSettle();
      pending.complete(checked());
      await tester.pumpAndSettle();
      expect(service.calls, 1);
      expect(find.byKey(const ValueKey('spending-notice')), findsNothing);
    },
  );

  testWidgets('switching to income clears an existing warning', (tester) async {
    final service = StubService(() async => checked());
    await openForm(tester, service, transactions: history());
    await fill(tester);
    await chooseFood(tester);
    await tester.pump(const Duration(milliseconds: 501));
    await tester.pump();
    expect(find.text(alert), findsOneWidget);
    final dropdown = find.byType(DropdownMenu<TxType>);
    await tester.ensureVisible(dropdown);
    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Income').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('spending-notice')), findsNothing);
    expect(find.byKey(const ValueKey('smart-tag-button')), findsNothing);
    expect(service.calls, 1);
  });

  testWidgets(
    'manual category checks only matching preceding history, excludes edited row',
    (tester) async {
      final service = StubService(() async => checked());
      TxInput? saved;
      await openForm(
        tester,
        service,
        existing: entry(20, date: DateTime(2026)),
        transactions: [
          ...history(),
          entry(20),
          entry(30, wallet: 2),
          entry(31, category: 'Transport'),
          entry(32, type: TxType.income),
          entry(33, date: DateTime(2027)),
          // Same timestamp as the edited row: only strictly earlier counts.
          entry(34, date: DateTime(2026)),
        ],
        onResult: (v) => saved = v,
      );
      await tester.pump(const Duration(milliseconds: 501));
      await tester.pump();
      expect(service.calls, 1);
      expect(service.selected, 'Food');
      expect(service.history, [10005, 10004, 10003, 10002, 10001]);
      expect(find.text(alert), findsOneWidget);
      await tapVisible(tester, find.byKey(const ValueKey('transaction-save')));
      await tester.pumpAndSettle();
      expect(saved?.name, '[Food] Past expense');
    },
  );

  testWidgets(
    'hosted suggestion starts a separate provisional check; confirming reuses it',
    (tester) async {
      late StubService service;
      service = StubService(
        () async => service.calls == 1 ? suggestion() : checked(),
      );
      await openForm(tester, service, transactions: history());
      await fill(tester);
      await tapVisible(tester, find.byKey(const ValueKey('smart-tag-button')));
      await tester.pump();
      await tester.pump();
      expect(service.calls, 1);
      expect(service.requests.first.selected, isNull);
      expect(find.text(alert), findsNothing);
      expect(
        find.text(
          'Checking against your recent Food expenses… (suggested category)',
        ),
        findsOneWidget,
      );
      await tester.pump(const Duration(milliseconds: 501));
      await tester.pump();
      expect(service.calls, 2);
      expect(service.requests[1].selected, 'Food');
      expect(service.requests[1].history, [10005, 10004, 10003, 10002, 10001]);
      expect(find.text(alert), findsOneWidget);
      expect(
        find.text('Based on the suggested category Food.'),
        findsOneWidget,
      );
      await tapVisible(
        tester,
        find.byKey(const ValueKey('smart-tag-suggestion')),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      // Identical inputs: the completed check is reused, not re-sent.
      expect(service.calls, 2);
      expect(find.text(alert), findsOneWidget);
      expect(find.byKey(const ValueKey('spending-provisional')), findsNothing);
    },
  );

  testWidgets('fewer than five same-category expenses skip checking', (
    tester,
  ) async {
    final service = StubService(() async => checked());
    await openForm(tester, service, transactions: history(4));
    await fill(tester);
    await chooseFood(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(service.calls, 0);
    expect(find.byKey(const ValueKey('spending-notice')), findsNothing);
  });

  testWidgets(
    'amount changes clear warnings immediately and debounce a normal recheck',
    (tester) async {
      late StubService service;
      service = StubService(() async => checked(unusual: service.calls == 1));
      await openForm(tester, service, transactions: history());
      await fill(tester);
      await chooseFood(tester);
      await tester.pump(const Duration(milliseconds: 501));
      await tester.pump();
      expect(find.text(alert), findsOneWidget);
      final amount = find.byKey(const ValueKey('transaction-amount'));
      await tester.ensureVisible(amount);
      await tester.enterText(amount, '100');
      await tester.pump();
      expect(find.text(alert), findsNothing);
      await tester.pump(const Duration(milliseconds: 250));
      await tester.enterText(amount, '120');
      await tester.pump(const Duration(milliseconds: 499));
      expect(service.calls, 1);
      await tester.pump(const Duration(milliseconds: 2));
      await tester.pump();
      expect(service.calls, 2);
      expect(find.byKey(const ValueKey('spending-notice')), findsNothing);
    },
  );

  testWidgets('category changes discard a pending response', (tester) async {
    final pending = Completer<AiPredictionResult?>();
    final service = StubService(() => pending.future);
    await openForm(tester, service, transactions: history());
    await fill(tester);
    await chooseFood(tester);
    await tester.pump(const Duration(milliseconds: 501));
    await tapVisible(tester, find.byKey(const ValueKey('category-Transport')));
    pending.complete(checked());
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('spending-notice')), findsNothing);
    expect(service.calls, 1);
  });

  testWidgets('unavailable spending check still allows categorized saving', (
    tester,
  ) async {
    TxInput? saved;
    await openForm(
      tester,
      StubService(() async => null),
      transactions: history(),
      onResult: (v) => saved = v,
    );
    await fill(tester);
    await chooseFood(tester);
    await tester.pump(const Duration(milliseconds: 501));
    await tester.pump();
    expect(
      find.text('Spending check unavailable. You can still save.'),
      findsOneWidget,
    );
    await tapVisible(tester, find.byKey(const ValueKey('transaction-save')));
    await tester.pumpAndSettle();
    expect(saved?.name, '[Food] Jollibee lunch');
  });

  testWidgets('saving while a check is pending ignores the late warning', (
    tester,
  ) async {
    final pending = Completer<AiPredictionResult?>();
    TxInput? saved;
    await openForm(
      tester,
      StubService(() => pending.future),
      transactions: history(),
      onResult: (v) => saved = v,
    );
    await fill(tester);
    await chooseFood(tester);
    await tester.pump(const Duration(milliseconds: 501));
    await tapVisible(tester, find.byKey(const ValueKey('transaction-save')));
    await tester.pumpAndSettle();
    pending.complete(checked());
    await tester.pumpAndSettle();
    expect(saved, isNotNull);
    expect(find.text(alert), findsNothing);
  });

  testWidgets('income never checks spending even with matching history', (
    tester,
  ) async {
    final service = StubService(() async => checked());
    await openForm(
      tester,
      service,
      transactions: history(),
      existing: entry(20, type: TxType.income, date: DateTime(2026)),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(service.calls, 0);
    expect(find.byKey(const ValueKey('spending-notice')), findsNothing);
  });

  group('issue #14: Smart Tag shortcut checks the suggested category', () {
    testWidgets(
      'meal seed then delayed Apply & Save: warning shown, tag saved unlearned',
      (tester) async {
        final service = StubService(() async => checked());
        TxInput? saved;
        await openForm(
          tester,
          service,
          transactions: usual('Food'),
          onResult: (v) => saved = v,
        );
        await fillDinner900(tester);
        await tapVisible(
          tester,
          find.byKey(const ValueKey('smart-tag-button')),
        );
        await tester.pump();
        expect(find.text('Suggested: Food'), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 501));
        await tester.pump();
        // The meal seed needs no classifier call; one spending check runs.
        expect(service.calls, 1);
        expect(service.requests.single.selected, 'Food');
        expect(service.requests.single.history, List.filled(5, 15000));
        expect(service.requests.single.cents, 90000);
        expect(find.text(alert), findsOneWidget);
        expect(
          find.text('Based on the suggested category Food.'),
          findsOneWidget,
        );
        expect(find.text('Apply & Save'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('transaction-save')));
        await tester.pumpAndSettle();
        expect(saved?.name, '[Food] Dinner');
        expect(saved?.amount, 90000);
        expect(saved?.rememberCategory, false);
        expect(service.calls, 1);
      },
    );

    testWidgets(
      'instant Apply & Save never waits and ignores the pending check',
      (tester) async {
        final pending = Completer<AiPredictionResult?>();
        final service = StubService(() => pending.future);
        var results = 0;
        TxInput? saved;
        await openForm(
          tester,
          service,
          transactions: usual('Food'),
          onResult: (v) {
            results++;
            saved = v;
          },
        );
        await fillDinner900(tester);
        await tapVisible(
          tester,
          find.byKey(const ValueKey('smart-tag-button')),
        );
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('transaction-save')));
        await tester.pumpAndSettle();
        expect(results, 1);
        expect(saved?.name, '[Food] Dinner');
        expect(saved?.rememberCategory, false);
        // Saved inside the debounce window: no check was sent.
        expect(service.calls, 0);
        pending.complete(checked());
        await tester.pump(const Duration(seconds: 1));
        expect(find.text(alert), findsNothing);
        expect(results, 1);
      },
    );

    testWidgets(
      'remembered preference decides the checked history, not the meal seed',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final memory = CategoryMemory(
          preferences: await SharedPreferences.getInstance(),
        );
        await memory.remember('Dinner', 'Entertainment');
        final service = StubService(() async => checked(unusual: false));
        TxInput? saved;
        await openForm(
          tester,
          service,
          categoryMemory: memory,
          transactions: [
            ...usual('Food'),
            for (final tx in usual('Entertainment', firstId: 10))
              Tx(
                id: tx.id,
                walletId: 1,
                name: tx.name,
                amount: 20000 + tx.id,
                type: TxType.expense,
                createdAt: tx.createdAt,
              ),
          ],
          onResult: (v) => saved = v,
        );
        await fillDinner900(tester);
        await tapVisible(
          tester,
          find.byKey(const ValueKey('smart-tag-button')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 501));
        await tester.pump();
        expect(service.requests.single.selected, 'Entertainment');
        expect(service.requests.single.history, [
          20014,
          20013,
          20012,
          20011,
          20010,
        ]);
        expect(
          find.text(
            'Within your usual Entertainment spending. (suggested category)',
          ),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('transaction-save')));
        await tester.pumpAndSettle();
        expect(saved?.name, '[Entertainment] Dinner');
        // An accepted automatic suggestion never rewrites memory.
        expect(saved?.rememberCategory, false);
      },
    );
  });

  testWidgets('warning and Save stay reachable at 320px with 2x text', (
    tester,
  ) async {
    await openForm(
      tester,
      StubService(() async => checked()),
      transactions: history(),
      size: const Size(320, 640),
      textScale: 2,
    );
    await fill(tester);
    await chooseFood(tester);
    await tester.pump(const Duration(milliseconds: 501));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text(alert), findsOneWidget);
    expect(
      find.byKey(const ValueKey('transaction-save')).hitTestable(),
      findsOneWidget,
    );
  });

  testWidgets('checked-normal status is distinct from unavailable', (
    tester,
  ) async {
    final service = StubService(() async => checked(unusual: false));
    await openForm(tester, service, transactions: history());
    await fill(tester);
    await chooseFood(tester);
    expect(
      find.text('Checking against your recent Food expenses…'),
      findsOneWidget,
    );
    await tester.pump(const Duration(milliseconds: 501));
    await tester.pump();
    expect(find.text('Within your usual Food spending.'), findsOneWidget);
    expect(find.byKey(const ValueKey('spending-notice')), findsNothing);
  });

  testWidgets('too little history says so instead of staying silent', (
    tester,
  ) async {
    final service = StubService(() async => checked());
    await openForm(tester, service, transactions: history(4));
    await fill(tester);
    await chooseFood(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(service.calls, 0);
    expect(
      find.text(
        'Spending check starts after 5 earlier Food expenses in this wallet.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('a reply with detection disabled is not shown as checked', (
    tester,
  ) async {
    final service = StubService(
      () async => const AiPredictionResult(
        category: 'Food',
        action: PredictionAction.manual,
        confidence: 1,
        isAnomaly: false,
        alert: null,
        deploymentEnabled: true,
        anomalyDetectionEnabled: false,
        releaseStage: 'smart_tag',
        requiresConfirmation: true,
        confidenceKind: 'manual_choice',
      ),
    );
    await openForm(tester, service, transactions: history());
    await fill(tester);
    await chooseFood(tester);
    await tester.pump(const Duration(milliseconds: 501));
    await tester.pump();
    expect(
      find.text('Spending check did not run for this entry.'),
      findsOneWidget,
    );
    expect(find.textContaining('Within your usual'), findsNothing);
  });

  testWidgets('more than 1,000 eligible rows sends only the latest 1,000', (
    tester,
  ) async {
    final service = StubService(() async => checked(unusual: false));
    final start = DateTime(2020);
    await openForm(
      tester,
      service,
      transactions: [
        for (var i = 1; i <= 1005; i++)
          Tx(
            id: i,
            walletId: 1,
            name: '[Food] Old',
            amount: i,
            type: TxType.expense,
            createdAt: start.add(Duration(hours: i)),
          ),
      ],
    );
    await fill(tester);
    await chooseFood(tester);
    await tester.pump(const Duration(milliseconds: 501));
    await tester.pump();
    final sent = service.requests.single.history!;
    expect(sent.length, 1000);
    expect(sent.first, 1005);
    expect(sent.last, 6);
  });

  for (final dark in [false, true]) {
    testWidgets(
      'warning fits 320px in ${dark ? 'dark' : 'light'} theme and save stays enabled',
      (tester) async {
        await openForm(
          tester,
          StubService(() async => checked()),
          transactions: history(),
          theme: dark ? AppTheme.dark : AppTheme.light,
          size: const Size(320, 800),
        );
        await fill(tester);
        await chooseFood(tester);
        await tester.pump(const Duration(milliseconds: 501));
        await tester.pump();
        await tester.ensureVisible(
          find.byKey(const ValueKey('spending-notice')),
        );
        await tester.pump();
        expect(find.text(alert), findsOneWidget);
        expect(
          tester
              .widget<FilledButton>(
                find.byKey(const ValueKey('transaction-save')),
              )
              .onPressed,
          isNotNull,
        );
      },
    );
  }
}
