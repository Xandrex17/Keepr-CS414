import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keepr/data/keepr_database.dart';
import 'package:keepr/main.dart';
import 'package:keepr/models/tx.dart';
import 'package:keepr/models/wallet.dart';
import 'package:keepr/services/keepr_intelligence_service.dart';
import 'package:keepr/state/keepr_state.dart';
import 'package:keepr/theme/app_theme.dart';
import 'package:keepr/widgets/insights_sheet.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// 2026-12-13 10:00 local; the month runs Dec 1 (inclusive) to Jan 1 (exclusive).
final now = DateTime(2026, 12, 13, 10);

final wallets = [
  Wallet(id: 1, name: 'Solo wallet', icon: 'wallet', isGroup: false),
  Wallet(id: 2, name: 'Barkada', icon: 'wallet', isGroup: true),
];

Tx tx(
  int id,
  DateTime at, {
  int wallet = 1,
  int cents = 15000,
  TxType type = TxType.expense,
  String name = '[Food] Lunch',
}) => Tx(
  id: id,
  walletId: wallet,
  name: name,
  amount: cents,
  type: type,
  createdAt: at,
);

final sample = [
  tx(1, DateTime(2026, 12, 1)), // first instant of the month: included
  tx(2, DateTime(2026, 11, 30, 23, 59)), // previous month
  tx(3, DateTime(2026, 12, 12), wallet: 2), // other wallet
  tx(4, DateTime(2026, 12, 20)), // future: excluded everywhere
  tx(5, DateTime(2026, 12, 5), type: TxType.income, name: 'Allowance'),
];

InsightsResult insightsResult({
  InsightsSource source = InsightsSource.live,
  double expense = 150,
  double income = 1000,
  String top = 'Food',
  double cpi = 1.66,
  bool cached = false,
  String region = 'PHILIPPINES',
  String decile = 'All Income Groups',
}) => InsightsResult(
  source: source,
  region: region,
  decile: decile,
  totalExpensePhp: expense,
  totalIncomePhp: income,
  topCategory: top,
  categoryComparison: [
    CategoryBenchmarkItem(
      category: 'Food',
      userSpendPhp: expense,
      userSharePct: expense > 0 ? 100 : 0,
      psaBenchmarkPct: 40.9,
      variancePct: expense > 0 ? 59.1 : -40.9,
    ),
  ],
  inflationErosionPhp: expense * cpi / 100,
  realValuePhp: expense / (1 + cpi / 100),
  macro: MacroBenchmark(
    inflationPct: cpi,
    year: 2025,
    isCachedFallback: cached,
  ),
);

const sampleCatalog = LocationCatalog(
  defaultRegion: 'PHILIPPINES',
  defaultDecile: 'All Income Groups',
  locations: ['PHILIPPINES', 'City of Las Piñas'],
  incomeDeciles: ['All Income Groups', '1st Decile'],
);

typedef InsightsCall = ({
  List<Tx> transactions,
  List<Wallet> wallets,
  String region,
  String decile,
});

class StubInsights extends KeeprIntelligenceService {
  StubInsights({this.reply, this.catalog});

  /// Answers each request; defaults to a live result.
  Future<InsightsResult?> Function(InsightsCall call)? reply;
  Future<LocationCatalog?> Function()? catalog;
  final calls = <InsightsCall>[];

  @override
  Future<InsightsResult?> fetchLiveInsights({
    required List<Tx> transactions,
    required List<Wallet> wallets,
    String region = 'PHILIPPINES',
    String decile = 'All Income Groups',
  }) {
    final call = (
      transactions: transactions,
      wallets: wallets,
      region: region,
      decile: decile,
    );
    calls.add(call);
    return reply?.call(call) ?? Future.value(insightsResult());
  }

  @override
  Future<LocationCatalog?> fetchLocations() =>
      catalog?.call() ?? Future.value(sampleCatalog);
}

Widget host(
  StubInsights service, {
  List<Tx>? transactions,
  int? selected,
  List<Wallet>? walletList,
  ThemeData? theme,
  double textScale = 1,
}) => MaterialApp(
  theme: theme ?? AppTheme.light,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context)
        .copyWith(textScaler: TextScaler.linear(textScale)),
    child: child!,
  ),
  home: Scaffold(
    body: InsightsSheet(
      wallets: walletList ?? wallets,
      transactions: transactions ?? sample,
      selectedWalletId: selected,
      service: service,
      clock: () => now,
    ),
  ),
);

List<int> ids(List<Tx> list) => [for (final t in list) t.id]..sort();

class _UnusedDatabase implements KeeprDatabase {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnsupportedError(
    'Unexpected database access: ${invocation.memberName}',
  );
}

void main() {
  group('insightsScope', () {
    test('this month is local month-to-date, inclusive of the 1st', () {
      final scoped = insightsScope(
        sample,
        wallets: wallets,
        walletId: null,
        period: InsightsPeriod.thisMonth,
        now: now,
      );
      expect(ids(scoped), [1, 3, 5]);
    });

    test('all time keeps older entries but still drops future ones', () {
      final scoped = insightsScope(
        sample,
        wallets: wallets,
        walletId: 1,
        period: InsightsPeriod.allTime,
        now: now,
      );
      expect(ids(scoped), [1, 2, 5]);
    });

    test('month and year rollover', () {
      final jan = DateTime(2027, 1, 1, 0, 0, 1);
      final scoped = insightsScope(
        [
          tx(1, DateTime(2026, 12, 31, 23, 59, 59)),
          tx(2, DateTime(2027, 1, 1)),
        ],
        wallets: wallets,
        walletId: null,
        period: InsightsPeriod.thisMonth,
        now: jan,
      );
      expect(ids(scoped), [2]);
    });

    test('a selected wallet that no longer exists means all wallets', () {
      final scoped = insightsScope(
        sample,
        wallets: wallets,
        walletId: 99,
        period: InsightsPeriod.thisMonth,
        now: now,
      );
      expect(ids(scoped), [1, 3, 5]);
    });
  });

  testWidgets('live result: scoped request, totals and top category', (
    tester,
  ) async {
    final service = StubInsights();
    await tester.pumpWidget(host(service, selected: 1));
    await tester.pumpAndSettle();
    expect(service.calls, hasLength(1));
    expect(ids(service.calls.single.transactions), [1, 5]);
    expect(service.calls.single.region, 'PHILIPPINES');
    expect(service.calls.single.decile, 'All Income Groups');
    // Wallet types come from the real wallet list, never a guess.
    expect(service.calls.single.wallets, wallets);
    expect(find.text('Solo wallet'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('insights-spent'))).data,
      '₱ 150.00',
    );
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('insights-top'))).data,
      'Food',
    );
    expect(find.text('+59.1 pts'), findsOneWidget);
    expect(find.textContaining('not money lost this period'), findsOneWidget);
  });

  testWidgets('no expenses: benchmark top category is never called yours', (
    tester,
  ) async {
    final service = StubInsights(
      reply: (_) async => insightsResult(
        source: InsightsSource.datasetFallback,
        expense: 0,
        income: 1000,
        top: 'Utilities & Housing',
      ),
    );
    await tester.pumpWidget(host(service, transactions: const []));
    await tester.pumpAndSettle();
    expect(find.text('No expenses in this period yet.'), findsOneWidget);
    expect(find.byKey(const ValueKey('insights-top')), findsNothing);
    expect(find.byKey(const ValueKey('insights-summary')), findsNothing);
    expect(
      find.textContaining('Largest household share: Utilities & Housing'),
      findsOneWidget,
    );
    expect(find.text('Income: ₱ 1,000.00'), findsOneWidget);
    expect(find.textContaining('not money lost'), findsNothing);
  });

  testWidgets('unavailable shows Retry, and Retry loads again', (tester) async {
    var fail = true;
    final service = StubInsights(
      reply: (_) async => fail ? null : insightsResult(),
    );
    await tester.pumpWidget(host(service));
    await tester.pumpAndSettle();
    expect(find.text('Insights are unavailable right now.'), findsOneWidget);
    fail = false;
    await tester.tap(find.byKey(const ValueKey('insights-retry')));
    await tester.pumpAndSettle();
    expect(service.calls, hasLength(2));
    expect(find.byKey(const ValueKey('insights-summary')), findsOneWidget);
  });

  testWidgets('a slow old reply never replaces the newer period', (
    tester,
  ) async {
    final first = Completer<InsightsResult?>();
    final service = StubInsights();
    service.reply = (call) => service.calls.length == 1
        ? first.future
        : Future.value(insightsResult(expense: 300));
    await tester.pumpWidget(host(service, selected: 1));
    await tester.pump();
    expect(find.byKey(const ValueKey('insights-loading')), findsOneWidget);
    await tester.tap(find.text('All time'));
    await tester.pumpAndSettle();
    expect(ids(service.calls.last.transactions), [1, 2, 5]);
    first.complete(insightsResult(expense: 150));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('insights-spent'))).data,
      '₱ 300.00',
    );
  });

  testWidgets('new app data reloads the sheet for the new scope', (
    tester,
  ) async {
    final service = StubInsights();
    await tester.pumpWidget(host(service, selected: 1));
    await tester.pumpAndSettle();
    expect(service.calls, hasLength(1));
    // Same inputs rebuild without a new request.
    await tester.pumpWidget(host(service, selected: 1));
    await tester.pumpAndSettle();
    expect(service.calls, hasLength(1));
    await tester.pumpWidget(
      host(
        service,
        selected: 1,
        transactions: [...sample, tx(6, DateTime(2026, 12, 10))],
      ),
    );
    await tester.pumpAndSettle();
    expect(service.calls, hasLength(2));
    expect(ids(service.calls.last.transactions), [1, 5, 6]);
    await tester.pumpWidget(host(service, selected: 2));
    await tester.pumpAndSettle();
    expect(ids(service.calls.last.transactions), [3]);
  });

  testWidgets('catalog failure keeps defaults usable and offers Retry', (
    tester,
  ) async {
    var catalogCalls = 0;
    final service = StubInsights(
      catalog: () async {
        catalogCalls++;
        return catalogCalls == 1 ? null : sampleCatalog;
      },
    );
    await tester.pumpWidget(host(service));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('insights-summary')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('insights-settings')));
    await tester.tap(find.byKey(const ValueKey('insights-settings')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('insights-catalog-unavailable')),
      findsOneWidget,
    );
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(catalogCalls, 2);
    expect(find.byKey(const ValueKey('insights-location')), findsOneWidget);
  });

  testWidgets('choosing an income group sends its exact catalog value', (
    tester,
  ) async {
    final service = StubInsights();
    await tester.pumpWidget(host(service));
    await tester.pumpAndSettle();
    final settings = find.byKey(const ValueKey('insights-settings'));
    await tester.ensureVisible(settings);
    await tester.tap(settings);
    await tester.pumpAndSettle();
    final decile = find.byKey(const ValueKey('insights-decile'));
    await tester.ensureVisible(decile);
    await tester.tap(decile);
    await tester.pumpAndSettle();
    await tester.tap(find.text('1st Decile').last);
    await tester.pumpAndSettle();
    expect(service.calls, hasLength(2));
    expect(service.calls.last.decile, '1st Decile');
    expect(service.calls.last.region, 'PHILIPPINES');
  });

  testWidgets('negative and cached CPI are labelled honestly', (tester) async {
    final service = StubInsights(
      reply: (_) async => insightsResult(cpi: -0.4, cached: true),
    );
    await tester.pumpWidget(host(service));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('insights-cpi'))).data,
      '-0.4% in 2025 (World Bank CPI) · saved figure, may not be the latest',
    );
  });

  for (final dark in [false, true]) {
    testWidgets(
      '320px, 2x text, ${dark ? 'dark' : 'light'}: no overflow, Retry reachable',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final service = StubInsights(reply: (_) async => null);
        await tester.pumpWidget(
          host(
            service,
            theme: dark ? AppTheme.dark : AppTheme.light,
            textScale: 2,
            walletList: [
              Wallet(
                id: 1,
                name: 'A very long wallet name for the family trip fund',
                icon: 'wallet',
                isGroup: false,
              ),
            ],
            selected: 1,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final retry = find.byKey(const ValueKey('insights-retry'));
        await tester.ensureVisible(retry);
        expect(retry.hitTestable(), findsOneWidget);
        service.reply = (_) async => insightsResult();
        await tester.tap(retry);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.drag(
          find.byKey(const ValueKey('insights-scroll')),
          const Offset(0, -2000),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('Insights action is on Home only', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final state = KeeprState(prefs, _UnusedDatabase());
    await tester.pumpWidget(
      ChangeNotifierProvider(create: (_) => state, child: const KeeprApp()),
    );
    await tester.pumpAndSettle();
    final action = find.byKey(const ValueKey('insights-action'));
    expect(action, findsOneWidget);
    expect(find.byTooltip('Insights'), findsOneWidget);
    await tester.tap(find.text('Wallets').last);
    await tester.pumpAndSettle();
    expect(action, findsNothing);
  });

  testWidgets('the sheet opens from the app state through showInsightsSheet', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final state = KeeprState(prefs, _UnusedDatabase());
    final service = StubInsights(
      reply: (_) async =>
          insightsResult(source: InsightsSource.datasetFallback, expense: 0),
    );
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showInsightsSheet(
                  context,
                  service: service,
                  clock: () => now,
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Insights'), findsOneWidget);
    expect(find.text('All Wallets'), findsOneWidget);
    expect(service.calls.single.transactions, isEmpty);
    expect(find.text('No wallets yet.'), findsOneWidget);
  });
}
