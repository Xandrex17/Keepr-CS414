import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:keepr/services/category_memory.dart';
import 'package:keepr/data/keepr_database.dart';
import 'package:keepr/models/intelligence.dart';
import 'package:keepr/models/tx.dart';
import 'package:keepr/models/wallet.dart';
import 'package:keepr/state/keepr_state.dart';
import 'package:keepr/widgets/transaction_form.dart';

import 'smart_tag_form_test.dart' show StubService, openForm, fill, tapVisible;

class MemoryDatabase implements KeeprDatabase {
  bool fail = false;
  final entries = <Tx>[];
  final walletList = [
    Wallet(id: 1, name: 'First', icon: 'wallet', isGroup: false),
    Wallet(id: 2, name: 'Second', icon: 'wallet', isGroup: false),
  ];
  @override
  Future<List<Wallet>> wallets() async => walletList;
  @override
  Future<List<Tx>> transactions() async => entries;
  @override
  Future<int> insertTransaction(Tx tx) async {
    if (fail) throw StateError('save failed');
    return entries.length + 1;
  }

  @override
  Future<void> updateTransaction(Tx tx) async {
    if (fail) throw StateError('save failed');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('$invocation');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  late CategoryMemory memory;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    memory = CategoryMemory(preferences: prefs);
  });
  test(
    'clear meal seeds work without training rows and avoid substring guesses',
    () async {
      for (final name in [
        'Dinner',
        'Breakfast',
        'LUNCH',
        'almusal',
        'hapunan',
        'Merienda!',
      ]) {
        final result = await memory.suggest(name);
        expect(result?.category, 'Food');
        expect(result?.remembered, false);
      }
      for (final name in [
        'Dinner table',
        'breakfast meeting venue',
        'maintenance',
        '',
      ]) {
        expect(await memory.suggest(name), isNull);
      }
      expect(prefs.containsKey(CategoryMemory.storageKey), false);
    },
  );
  test(
    'common PH expense names suggest one category by exact name only',
    () async {
      const expected = {
        'Meralco bill': 'Utilities & Housing',
        'Globe load': 'Communication',
        'Beep load': 'Transport',
        'JEEPNEY': 'Transport',
        'Netflix': 'Entertainment',
        'Biogesic': 'Health',
        'Tuition fee': 'Education',
        'Ukay-ukay': 'Shopping & Clothing',
        'Gupit': 'Personal Care',
        'Tapsilog.': 'Food',
        'Abuloy': 'Others',
      };
      for (final entry in expected.entries) {
        final result = await memory.suggest(entry.key);
        expect(result?.category, entry.value, reason: entry.key);
        expect(result?.remembered, false);
        expect(result?.meal, false);
      }
      for (final name in [
        'Meralco bill for lola',
        'netflix and chill snacks',
        'water refill',
        'pet food',
        'laundry',
        'philhealth',
        'sss',
        'pag-ibig',
        'load',
        'gas',
      ]) {
        expect(await memory.suggest(name), isNull, reason: name);
      }
      expect((await memory.suggest('dinner'))?.meal, true);
    },
  );
  test('every common name maps to a Keepr category in normalized form', () {
    for (final entry in CategoryMemory.commonNames.entries) {
      expect(keeprCategories, contains(entry.value), reason: entry.key);
      expect(entry.key, entry.key.toLowerCase().trim(), reason: entry.key);
    }
  });
  test('saved choice overrides a common expense name', () async {
    await memory.remember('Netflix', 'Others');
    final result = await memory.suggest('netflix');
    expect(result?.category, 'Others');
    expect(result?.remembered, true);
  });
  test('latest correction survives a fresh instance and overrides built-in meal seed', () async {
    await memory.remember('  Dinner  ', 'Entertainment');
    expect(
      (await CategoryMemory(preferences: prefs).suggest('DINNER!'))?.category,
      'Entertainment',
    );
    await memory.remember('Dinner', 'Food');
    final result = await memory.suggest('[Food] dinner');
    expect(result?.category, 'Food');
    expect(result?.remembered, true);
  });
  test(
    'malformed preferences and invalid labels do not break suggestions',
    () async {
      await prefs.setString(CategoryMemory.storageKey, 'bad JSON');
      expect((await memory.suggest('Breakfast'))?.category, 'Food');
      expect(await memory.remember('unknown', 'Invented category'), false);
      expect(await memory.remember('', 'Food'), false);
      await prefs.setString(
        CategoryMemory.storageKey,
        jsonEncode({'dinner': 'Invalid', 'taxi': 'Transport'}),
      );
      expect((await memory.suggest('Dinner'))?.category, 'Food');
      expect((await memory.suggest('taxi'))?.category, 'Transport');
    },
  );
  test(
    'memory remains bounded and replacing an entry makes it most recent',
    () async {
      await prefs.setString(
        CategoryMemory.storageKey,
        jsonEncode({for (var i = 0; i < 500; i++) 'note $i': 'Food'}),
      );
      await memory.remember('note 0', 'Health');
      await memory.remember('new note', 'Transport');
      expect(await memory.suggest('note 1'), isNull);
      expect((await memory.suggest('note 0'))?.category, 'Health');
      expect(
        (jsonDecode(prefs.getString(CategoryMemory.storageKey)!) as Map).length,
        500,
      );
    },
  );
  test('only successful manual expense saves teach memory; latest wallet survives reload', () async {
    final db = MemoryDatabase();
    final state = KeeprState(prefs, db);
    await state.load();
    expect(state.preferredEntryWalletId, 1);
    await state.addTransaction(
      walletId: 2,
      name: '[Food] Dinner',
      amount: 10000,
      type: TxType.expense,
      createdAt: DateTime(2026),
      rememberCategory: true,
    );
    expect((await memory.suggest('dinner'))?.remembered, true);
    final restarted = KeeprState(prefs, db);
    await restarted.load();
    expect(restarted.preferredEntryWalletId, 2);
    restarted.select(1);
    expect(restarted.preferredEntryWalletId, 1);
    restarted.select(null);
    expect(restarted.preferredEntryWalletId, 2);
    await state.addTransaction(
      walletId: 1,
      name: '[Health] Allowance',
      amount: 10000,
      type: TxType.income,
      createdAt: DateTime(2026),
      rememberCategory: true,
    );
    expect(await memory.suggest('Allowance'), isNull);
    await state.addTransaction(
      walletId: 1,
      name: '[Transport] Auto guess',
      amount: 10000,
      type: TxType.expense,
      createdAt: DateTime(2026),
    );
    expect(await memory.suggest('Auto guess'), isNull);
    db.fail = true;
    await expectLater(
      state.addTransaction(
        walletId: 2,
        name: '[Health] Failed note',
        amount: 10000,
        type: TxType.expense,
        createdAt: DateTime(2026),
        rememberCategory: true,
      ),
      throwsStateError,
    );
    expect(await memory.suggest('Failed note'), isNull);
    expect(state.preferredEntryWalletId, 1);
  });
  test(
    'editing with a manual correction updates the saved preference',
    () async {
      final state = KeeprState(prefs, MemoryDatabase());
      await state.load();
      await state.addTransaction(
        walletId: 1,
        name: '[Food] Dinner',
        amount: 10000,
        type: TxType.expense,
        createdAt: DateTime(2026),
        rememberCategory: true,
      );
      await state.updateTransaction(
        1,
        walletId: 2,
        name: '[Entertainment] Dinner',
        amount: 10000,
        type: TxType.expense,
        createdAt: DateTime(2026),
        rememberCategory: true,
      );
      expect((await memory.suggest('Dinner'))?.category, 'Entertainment');
      expect(state.preferredEntryWalletId, 2);
    },
  );
  test('deleted last-used wallet falls back to an available wallet', () async {
    await prefs.setInt('lastEntryWalletId', 99);
    final state = KeeprState(prefs, MemoryDatabase());
    await state.load();
    expect(state.preferredEntryWalletId, 1);
  });
  testWidgets(
    'seeded Smart Tag requires confirmation and does not call the API',
    (tester) async {
      final service = StubService(() async => null);
      TxInput? saved;
      await openForm(
        tester,
        service,
        categoryMemory: memory,
        onResult: (v) => saved = v,
      );
      await fill(tester, name: 'Dinner');
      expect(find.text('Suggested: Food'), findsNothing);
      await tapVisible(tester, find.byKey(const ValueKey('smart-tag-button')));
      await tester.pumpAndSettle();
      expect(service.calls, 0);
      expect(find.text('Suggested: Food'), findsOneWidget);
      expect(find.text('Common meal name. Tap to apply.'), findsOneWidget);
      await tapVisible(
        tester,
        find.byKey(const ValueKey('smart-tag-suggestion')),
      );
      await tapVisible(tester, find.byKey(const ValueKey('transaction-save')));
      await tester.pumpAndSettle();
      expect(saved?.name, '[Food] Dinner');
      expect(saved?.rememberCategory, false);
    },
  );
  testWidgets('common expense name shows its own caption without the API', (
    tester,
  ) async {
    final service = StubService(() async => null);
    await openForm(tester, service, categoryMemory: memory);
    await fill(tester, name: 'Meralco bill');
    await tapVisible(tester, find.byKey(const ValueKey('smart-tag-button')));
    await tester.pumpAndSettle();
    expect(service.calls, 0);
    expect(find.text('Suggested: Utilities & Housing'), findsOneWidget);
    expect(find.text('Common expense name. Tap to apply.'), findsOneWidget);
    expect(find.textContaining('Confidence'), findsNothing);
  });
  testWidgets('saved preference wins, with no fabricated model confidence', (
    tester,
  ) async {
    await memory.remember('Dinner', 'Entertainment');
    final service = StubService(() async => null);
    await openForm(tester, service, categoryMemory: memory);
    await fill(tester, name: 'Dinner');
    await tapVisible(tester, find.byKey(const ValueKey('smart-tag-button')));
    await tester.pumpAndSettle();
    expect(find.text('Suggested: Entertainment'), findsOneWidget);
    expect(find.text('Your saved category. Tap to apply.'), findsOneWidget);
    expect(find.textContaining('Confidence'), findsNothing);
    expect(service.calls, 0);
  });
  testWidgets(
    'manual selection only returns learning intent until persistence succeeds',
    (tester) async {
      final service = StubService(() async => null);
      TxInput? saved;
      await openForm(
        tester,
        service,
        categoryMemory: memory,
        onResult: (v) => saved = v,
      );
      await fill(tester, name: 'My usual order');
      await tapVisible(tester, find.byKey(const ValueKey('category-Food')));
      expect(await memory.suggest('My usual order'), isNull);
      await tapVisible(tester, find.byKey(const ValueKey('transaction-save')));
      await tester.pumpAndSettle();
      expect(saved?.rememberCategory, true);
      // The caller persists after SQLite succeeds; form confirmation alone never writes.
      expect(await memory.suggest('My usual order'), isNull);
    },
  );
  testWidgets(
    'save remains visible while expanded categories scroll on a small screen',
    (tester) async {
      await openForm(
        tester,
        StubService(() async => null),
        categoryMemory: memory,
        size: const Size(320, 600),
      );
      await fill(tester);
      await tapVisible(tester, find.text('Choose manually'));
      final save = find.byKey(const ValueKey('transaction-save'));
      expect(save.hitTestable(), findsOneWidget);
      final position = tester.getTopLeft(save);
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -400),
      );
      await tester.pumpAndSettle();
      expect(save.hitTestable(), findsOneWidget);
      expect(tester.getTopLeft(save), position);
    },
  );
  testWidgets('discarding a manual category never teaches memory', (
    tester,
  ) async {
    TxInput? saved;
    await openForm(
      tester,
      StubService(() async => null),
      categoryMemory: memory,
      onResult: (value) => saved = value,
    );
    await fill(tester, name: 'Discarded order');
    await tapVisible(tester, find.byKey(const ValueKey('category-Food')));
    await tapVisible(tester, find.text('Discard'));
    await tester.pumpAndSettle();
    expect(saved, isNull);
    expect(await memory.suggest('Discarded order'), isNull);
  });

  testWidgets('pinned save remains reachable with keyboard insets', (
    tester,
  ) async {
    await openForm(
      tester,
      StubService(() async => null),
      categoryMemory: memory,
      size: const Size(320, 640),
    );
    tester.view.viewInsets = FakeViewPadding(
      bottom: 240 * tester.view.devicePixelRatio,
    );
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('transaction-save')).hitTestable(),
      findsOneWidget,
    );
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -400),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('transaction-save')).hitTestable(),
      findsOneWidget,
    );
  });
  testWidgets(
    'Apply and Save explicitly confirms a pending suggestion in one tap',
    (tester) async {
      TxInput? saved;
      await openForm(
        tester,
        StubService(() async => null),
        categoryMemory: memory,
        onResult: (value) => saved = value,
      );
      await fill(tester, name: 'Breakfast');
      await tapVisible(tester, find.byKey(const ValueKey('smart-tag-button')));
      await tester.pumpAndSettle();
      expect(find.text('Apply & Save'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('transaction-save')));
      await tester.pumpAndSettle();
      expect(saved?.name, '[Food] Breakfast');
      expect(saved?.rememberCategory, false);
    },
  );
}
