import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:keepr/models/tx.dart';
import 'package:keepr/models/wallet.dart';
import 'package:keepr/services/keepr_intelligence_service.dart';

Map<String, dynamic> prediction({
  String action = 'suggest',
  String? category = 'Food',
}) => {
  'category': category,
  'action': action,
  'confidence': 0.9,
  'is_anomaly': false,
  'alert': null,
  'deployment_enabled': true,
  'anomaly_detection_enabled': false,
  'release_stage': 'smart_tag',
  'requires_confirmation': action == 'suggest',
  'confidence_kind': action == 'manual' ? 'manual_choice' : 'model_score',
};

Map<String, dynamic> insights({
  String source = 'live',
  String region = 'PHILIPPINES',
}) => {
  'source': source,
  'region': region,
  'decile': 'All Income Groups',
  'total_expense_php': 125.5,
  'total_income_php': 1000,
  'top_category': 'Food',
  'category_comparison': [
    {
      'category': 'Food',
      'user_spend_php': 125.5,
      'user_share_pct': 100,
      'psa_benchmark_pct': 40.9,
      'variance_pct': 59.1,
    },
  ],
  'inflation_erosion_php': 2.08,
  'real_value_php': 123.45,
  'macro': {
    'ph_cpi_inflation_pct': 1.66,
    'cpi_year': 2025,
    'is_cached_fallback': false,
  },
};

http.Response jsonResponse(Object? body, [int status = 200]) =>
    http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json'},
    );

class SlowClient extends http.BaseClient {
  bool aborted = false;
  bool closed = false;
  final bool slowBody;
  SlowClient({this.slowBody = false});

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final abortable = request as http.AbortableRequest;
    final cancelled = abortable.abortTrigger!.then((_) {
      aborted = true;
    });
    if (slowBody) {
      return http.StreamedResponse(
        Stream<List<int>>.fromFuture(cancelled.then((_) => <int>[])),
        200,
      );
    }
    await cancelled;
    throw http.RequestAbortedException(request.url);
  }

  @override
  void close() {
    closed = true;
  }
}

void main() {
  test(
    'prediction converts centavos and sends exact wallet metadata',
    () async {
      final client = MockClient((request) async {
        expect(request.url.toString(), 'https://example.test/api/ai/predict');
        expect(request.headers['content-type'], contains('application/json'));
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body, {
          'name': 'Lunch',
          'amount': 125.5,
          'wallet_type': 'group',
        });
        return jsonResponse(prediction());
      });
      addTearDown(client.close);
      final result =
          await KeeprIntelligenceService(
            client: client,
            baseUri: Uri.parse('https://example.test'),
          ).analyzeTransaction(
            name: ' Lunch ',
            amountCents: 12550,
            walletType: 'group',
          );
      expect(result?.category, 'Food');
      expect(result?.action, PredictionAction.suggest);
      expect(result?.requiresConfirmation, isTrue);
      expect(result?.confidence, 0.9);
    },
  );

  test('manual category, history and allowance retain PHP units', () async {
    final history = [10000, 12550, 1];
    final client = MockClient((request) async {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['selected_category'], 'Transport');
      expect(body['history_amounts'], [100.0, 125.5, 0.01]);
      expect(body['allowance_php'], 200.0);
      return jsonResponse(prediction(action: 'manual', category: 'Transport'));
    });
    addTearDown(client.close);
    final result = await KeeprIntelligenceService(client: client)
        .analyzeTransaction(
          name: 'Lunch',
          amountCents: 15000,
          walletType: 'solo',
          selectedCategory: ' Transport ',
          historyAmountCents: history,
          allowanceCents: 20000,
        );
    expect(result?.action, PredictionAction.manual);
    expect(result?.category, 'Transport');
    expect(result?.requiresConfirmation, isFalse);
    expect(history, [10000, 12550, 1]);
  });

  test('manual override mismatch is a failure instead of silently replacing choice', () async {
    final client = MockClient((_) async => jsonResponse(prediction()));
    addTearDown(client.close);
    expect(
      await KeeprIntelligenceService(client: client).analyzeTransaction(
        name: 'Lunch',
        amountCents: 15000,
        walletType: 'solo',
        selectedCategory: 'Transport',
      ),
      isNull,
    );
  });

  test('choose_category remains abstention instead of Others', () async {
    final client = MockClient(
      (_) async =>
          jsonResponse(prediction(action: 'choose_category', category: null)),
    );
    addTearDown(client.close);
    final result = await KeeprIntelligenceService(client: client)
        .analyzeTransaction(
          name: 'GCash payment',
          amountCents: 100,
          walletType: 'solo',
        );
    expect(result?.action, PredictionAction.chooseCategory);
    expect(result?.category, isNull);
  });

  test(
    'malformed, unknown and unsafe prediction responses return null',
    () async {
      for (final payload in [
        <String, dynamic>{},
        [],
        {'detail': 'error'},
        {...prediction(), 'confidence': '0.9'},
        {...prediction(), 'confidence': 1.5},
        {...prediction(), 'category': 'Unknown'},
        {...prediction(), 'action': 'save'},
        {...prediction(), 'requires_confirmation': false},
        {...prediction(), 'deployment_enabled': false},
        {...prediction(), 'confidence_kind': 'guaranteed_accuracy'},
        {...prediction(), 'is_anomaly': true, 'alert': null},
      ]) {
        final client = MockClient((_) async => jsonResponse(payload));
        expect(
          await KeeprIntelligenceService(client: client).analyzeTransaction(
            name: 'Lunch',
            amountCents: 100,
            walletType: 'solo',
          ),
          isNull,
        );
        client.close();
      }
    },
  );

  test('HTTP errors, invalid JSON and network errors return null', () async {
    final clients = [
      MockClient((_) async => jsonResponse({'detail': 'invalid'}, 422)),
      MockClient((_) async => http.Response('server error', 500)),
      MockClient((_) async => http.Response('not JSON', 200)),
      MockClient((_) async => throw http.ClientException('offline')),
    ];
    for (final client in clients) {
      expect(
        await KeeprIntelligenceService(client: client).analyzeTransaction(
          name: 'Lunch',
          amountCents: 100,
          walletType: 'solo',
        ),
        isNull,
      );
      client.close();
    }
  });

  test(
    'deadline aborts both waiting-for-headers and stalled response bodies',
    () async {
      for (final slowBody in [false, true]) {
        final client = SlowClient(slowBody: slowBody);
        final result =
            await KeeprIntelligenceService(
              client: client,
              timeout: const Duration(milliseconds: 10),
            ).analyzeTransaction(
              name: 'Lunch',
              amountCents: 100,
              walletType: 'solo',
            );
        expect(result, isNull);
        await Future<void>.delayed(Duration.zero);
        expect(client.aborted, isTrue);
        expect(client.closed, isFalse); // Caller still owns injected client.
        client.close();
      }
    },
  );

  test(
    'insights resolve group/solo wallets and preserve income/timestamps',
    () async {
      final transactions = [
        Tx(
          id: 1,
          walletId: 7,
          name: '[Food] Lunch',
          amount: 12550,
          type: TxType.expense,
          createdAt: DateTime.utc(2026, 12, 10, 9),
        ),
        Tx(
          id: 2,
          walletId: 8,
          name: 'Salary',
          amount: 100000,
          type: TxType.income,
          createdAt: DateTime.utc(2026, 12, 10, 10),
        ),
      ];
      final client = MockClient((request) async {
        expect(request.url.path, '/api/ds/analyze-live');
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final rows = body['transactions'] as List;
        expect(rows[0]['amount'], 125.5);
        expect(rows[0]['wallet_type'], 'group');
        expect(rows[0]['type'], 'expense');
        expect(rows[0]['timestamp'], '2026-12-10T09:00:00.000Z');
        expect(rows[1]['amount'], 1000.0);
        expect(rows[1]['wallet_type'], 'solo');
        expect(rows[1]['type'], 'income');
        return jsonResponse(insights());
      });
      addTearDown(client.close);
      final result = await KeeprIntelligenceService(client: client)
          .fetchLiveInsights(
            transactions: transactions,
            wallets: [
              Wallet(id: 7, name: 'Group', icon: 'wallet', isGroup: true),
              Wallet(id: 8, name: 'Solo', icon: 'wallet'),
            ],
          );
      expect(result?.source, InsightsSource.live);
      expect(result?.totalExpensePhp, 125.5);
      expect(result?.totalIncomePhp, 1000);
      expect(result?.macro.inflationPct, 1.66);
      expect(result?.categoryComparison.single.variancePct, 59.1);
      expect(transactions.first.amount, 12550);
    },
  );

  test(
    'empty list asks for dataset fallback and preserves accented region',
    () async {
      final client = MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['transactions'], isEmpty);
        expect(body['region'], 'City of Las Piñas');
        expect(body['decile'], '3rd Decile');
        return jsonResponse({
          ...insights(source: 'dataset_fallback', region: 'City of Las Piñas'),
          'total_expense_php': 0,
          'total_income_php': 0,
          'decile': '3rd Decile',
        });
      });
      addTearDown(client.close);
      final result = await KeeprIntelligenceService(client: client)
          .fetchLiveInsights(
            transactions: [],
            wallets: [],
            region: 'City of Las Piñas',
            decile: '3rd Decile',
          );
      expect(result?.source, InsightsSource.datasetFallback);
      expect(result?.totalExpensePhp, 0);
      expect(result?.region, 'City of Las Piñas');
    },
  );

  test(
    'missing wallet mapping fails rather than guessing solo or dropping data',
    () async {
      var calls = 0;
      final client = MockClient((_) async {
        calls++;
        return jsonResponse(insights());
      });
      addTearDown(client.close);
      final transaction = Tx(
        id: 1,
        walletId: 99,
        name: 'Lunch',
        amount: 100,
        type: TxType.expense,
        createdAt: DateTime.utc(2026),
      );
      expect(
        await KeeprIntelligenceService(client: client)
            .fetchLiveInsights(transactions: [transaction], wallets: []),
        isNull,
      );
      expect(calls, 0);
    },
  );

  test('malformed insights and CPI numbers return null', () async {
    for (final payload in [
      {...insights(), 'total_expense_php': '125'},
      {
        ...insights(),
        'category_comparison': [42],
      },
      {
        ...insights(),
        'macro': {
          'ph_cpi_inflation_pct': 1.66,
          'cpi_year': 2025.5,
          'is_cached_fallback': false,
        },
      },
    ]) {
      final client = MockClient((_) async => jsonResponse(payload));
      expect(
        await KeeprIntelligenceService(client: client)
            .fetchLiveInsights(transactions: [], wallets: []),
        isNull,
      );
      client.close();
    }
  });

  test('invalid prediction inputs do not send a request', () async {
    var calls = 0;
    final client = MockClient((_) async {
      calls++;
      return jsonResponse(prediction());
    });
    addTearDown(client.close);
    final service = KeeprIntelligenceService(client: client);
    expect(
      await service.analyzeTransaction(
        name: ' ',
        amountCents: 100,
        walletType: 'solo',
      ),
      isNull,
    );
    expect(
      await service.analyzeTransaction(
        name: 'Lunch',
        amountCents: -1,
        walletType: 'solo',
      ),
      isNull,
    );
    expect(
      await service.analyzeTransaction(
        name: 'Lunch',
        amountCents: 100,
        walletType: 'shared',
      ),
      isNull,
    );
    expect(
      await service.analyzeTransaction(
        name: 'Lunch',
        amountCents: 100,
        walletType: 'solo',
        historyAmountCents: [-1],
      ),
      isNull,
    );
    expect(calls, 0);
  });

  group('fetchLocations', () {
    Map<String, dynamic> catalog({
      List<String>? locations,
      List<String>? deciles,
      Object? count,
      String region = 'PHILIPPINES',
      String decile = 'All Income Groups',
    }) {
      final list =
          locations ?? ['PHILIPPINES', 'City of Las Piñas', 'NCR (Metro)*'];
      return {
        'count': count ?? list.length,
        'default_region': region,
        'default_decile': decile,
        'income_deciles':
            deciles ?? ['All Income Groups', '1st Decile', '10th Decile'],
        'locations': list,
      };
    }

    Future<LocationCatalog?> fetchWith(http.Client client) =>
        KeeprIntelligenceService(
          client: client,
          baseUri: Uri.parse('https://example.test'),
        ).fetchLocations();

    test('GETs the catalog and keeps canonical identifiers', () async {
      final client = MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.toString(), 'https://example.test/api/ds/locations');
        expect(request.headers.containsKey('content-type'), isFalse);
        return jsonResponse(catalog());
      });
      addTearDown(client.close);
      final result = await fetchWith(client);
      expect(result?.locations, [
        'PHILIPPINES',
        'City of Las Piñas',
        'NCR (Metro)*',
      ]);
      expect(result?.incomeDeciles.length, 3);
      expect(result?.defaultRegion, 'PHILIPPINES');
      expect(result?.defaultDecile, 'All Income Groups');
    });

    test('malformed catalogs return null', () async {
      final bad = <Object?>[
        catalog(count: 2),
        catalog(locations: ['PHILIPPINES', 'PHILIPPINES']),
        catalog(region: 'Atlantis'),
        catalog(decile: '11th Decile'),
        catalog(locations: []),
        catalog(deciles: ['All Income Groups', '']),
        {...catalog(), 'locations': 'PHILIPPINES'},
        catalog(locations: [for (var i = 0; i < 1001; i++) 'Place $i']),
        [catalog()],
      ];
      for (final body in bad) {
        final client = MockClient((_) async => jsonResponse(body));
        addTearDown(client.close);
        expect(await fetchWith(client), isNull, reason: '$body');
      }
    });

    test('HTTP errors return null', () async {
      final client = MockClient(
        (_) async => jsonResponse({'detail': 'x'}, 503),
      );
      addTearDown(client.close);
      expect(await fetchWith(client), isNull);
    });

    test('an oversized body is rejected while streaming', () async {
      final chunks = <int>[];
      final client = MockClient.streaming((request, _) async {
        final big = List<int>.filled(64 * 1024, 0x20);
        return http.StreamedResponse(
          Stream.fromIterable([for (var i = 0; i < 8; i++) big]).map((chunk) {
            chunks.add(chunk.length);
            return chunk;
          }),
          200,
        );
      });
      addTearDown(client.close);
      expect(await fetchWith(client), isNull);
      // Reading stopped once the 256 KiB limit was passed.
      expect(chunks.length, lessThan(8));
    });

    test('a declared oversized length is rejected', () async {
      final client = MockClient.streaming(
        (request, _) async => http.StreamedResponse(
          Stream.value(utf8.encode(jsonEncode(catalog()))),
          200,
          contentLength: KeeprIntelligenceService.maxCatalogBytes + 1,
        ),
      );
      addTearDown(client.close);
      expect(await fetchWith(client), isNull);
    });

    test(
      'timeout aborts the request and leaves an injected client open',
      () async {
        final client = SlowClient(slowBody: true);
        final result = await KeeprIntelligenceService(
          client: client,
          baseUri: Uri.parse('https://example.test'),
          timeout: const Duration(milliseconds: 20),
        ).fetchLocations();
        expect(result, isNull);
        await Future<void>.delayed(Duration.zero);
        expect(client.aborted, isTrue);
        expect(client.closed, isFalse);
        client.close();
      },
    );
  });

  test(
    'timeout configuration cannot silently exceed the interactive deadline',
    () {
      expect(
        () => KeeprIntelligenceService(timeout: const Duration(seconds: 4)),
        throwsArgumentError,
      );
      expect(
        () => KeeprIntelligenceService(timeout: Duration.zero),
        throwsArgumentError,
      );
    },
  );
}
