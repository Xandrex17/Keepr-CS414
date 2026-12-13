import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:keepr/config/api_config.dart';
import 'package:keepr/models/intelligence.dart';
import 'package:keepr/models/tx.dart';
import 'package:keepr/models/wallet.dart';

export 'package:keepr/models/intelligence.dart';

/// Stateless API boundary. Failures return null; SQLite/local saving stays independent.
class KeeprIntelligenceService {
  KeeprIntelligenceService({
    this._client,
    Uri? baseUri,
    Duration timeout = const Duration(seconds: 3),
  }) : _baseUri = baseUri ?? keeprApiBaseUri,
       _timeout = timeout {
    if (timeout <= Duration.zero || timeout > const Duration(seconds: 3)) {
      throw ArgumentError.value(
        timeout,
        'timeout',
        'Must be positive and at most three seconds',
      );
    }
  }

  // An injected client remains owned by its caller. Otherwise each request gets
  // its own client, closed on success, failure or timeout.
  final http.Client? _client;
  final Uri _baseUri;
  final Duration _timeout;

  Future<AiPredictionResult?> analyzeTransaction({
    required String name,
    required int amountCents,
    required String walletType,
    String? selectedCategory,
    List<int>? historyAmountCents,
    int? allowanceCents,
  }) async {
    final selected = selectedCategory?.trim();
    if (name.trim().isEmpty ||
        name.length > 120 ||
        amountCents < 0 ||
        !const ['solo', 'group'].contains(walletType) ||
        (selected != null &&
            selected.isNotEmpty &&
            !keeprCategories.contains(selected)) ||
        (historyAmountCents != null &&
            (historyAmountCents.length > 1000 ||
                historyAmountCents.any((v) => v < 0))) ||
        (allowanceCents != null && allowanceCents < 0)) {
      return null;
    }
    final body = <String, dynamic>{
      'name': name.trim(),
      'amount': amountCents / 100.0,
      'wallet_type': walletType,
      if (selected != null && selected.isNotEmpty)
        'selected_category': selected,
      if (historyAmountCents != null)
        'history_amounts': historyAmountCents.map((v) => v / 100.0).toList(),
      if (allowanceCents != null) 'allowance_php': allowanceCents / 100.0,
    };
    return _post('api/ai/predict', body, (json) {
      final result = AiPredictionResult.fromJson(json);
      if (selected != null &&
          selected.isNotEmpty &&
          (result.action != PredictionAction.manual ||
              result.category != selected)) {
        throw const FormatException(
          'Response did not preserve the manual choice',
        );
      }
      return result;
    });
  }

  Future<InsightsResult?> fetchLiveInsights({
    required List<Tx> transactions,
    required List<Wallet> wallets,
    String region = 'PHILIPPINES',
    String decile = 'All Income Groups',
  }) async {
    if (region.trim().isEmpty || decile.trim().isEmpty) return null;
    final byId = {for (final wallet in wallets) wallet.id: wallet};
    if (byId.length != wallets.length) return null;
    final payload = <Map<String, dynamic>>[];
    for (final transaction in transactions) {
      final wallet = byId[transaction.walletId];
      // Never guess solo for a missing wallet or silently drop a transaction.
      if (wallet == null ||
          transaction.amount < 0 ||
          transaction.name.trim().isEmpty) {
        return null;
      }
      payload.add({
        'name': transaction.name,
        'amount': transaction.amount / 100.0,
        'type': transaction.isExpense ? 'expense' : 'income',
        'timestamp': transaction.createdAt.toUtc().toIso8601String(),
        'wallet_type': wallet.isGroup ? 'group' : 'solo',
      });
    }
    // POST supports an empty list and returns a full dataset_fallback comparison.
    // This avoids confusing GET insights' sample annual budget with user totals.
    return _post('api/ds/analyze-live', {
      'region': region.trim(),
      'decile': decile.trim(),
      'transactions': payload,
    }, InsightsResult.fromJson);
  }

  /// Largest locations catalog body accepted, checked while streaming.
  static const maxCatalogBytes = 256 * 1024;

  /// PSA FIES locations and income deciles for the Insights comparison.
  Future<LocationCatalog?> fetchLocations() => _send(
    'GET',
    'api/ds/locations',
    null,
    LocationCatalog.fromJson,
    maxBytes: maxCatalogBytes,
  );

  Future<T?> _post<T>(
    String path,
    Map<String, dynamic> body,
    T Function(Map<String, dynamic>) parse,
  ) => _send('POST', path, body, parse);

  /// One deadline covers headers and body. With [maxBytes], the body is read
  /// in chunks and the request is abandoned as soon as it grows too large.
  Future<T?> _send<T>(
    String method,
    String path,
    Map<String, dynamic>? body,
    T Function(Map<String, dynamic>) parse, {
    int? maxBytes,
  }) async {
    final connection = _client ?? http.Client();
    final abort = Completer<void>();
    try {
      if (!const ['http', 'https'].contains(_baseUri.scheme) ||
          _baseUri.host.isEmpty ||
          _baseUri.hasQuery ||
          _baseUri.hasFragment) {
        return null;
      }
      final base = _baseUri.path.endsWith('/')
          ? _baseUri
          : _baseUri.replace(path: '${_baseUri.path}/');
      final request = http.AbortableRequest(
        method,
        base.resolve(path),
        abortTrigger: abort.future,
      )..headers['Accept'] = 'application/json';
      if (body != null) {
        request
          ..headers['Content-Type'] = 'application/json; charset=utf-8'
          ..body = jsonEncode(body);
      }
      final (status, bytes) = await connection
          .send(request)
          .then((response) => _readBody(response, maxBytes))
          .timeout(
            _timeout,
            onTimeout: () {
              abort.complete();
              throw TimeoutException('Keepr API request timed out');
            },
          );
      if (status != 200) return null;
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map<String, dynamic>) return null;
      return parse(decoded);
    } on Exception {
      return null;
    } finally {
      if (!abort.isCompleted) abort.complete();
      if (_client == null) connection.close();
    }
  }

  static Future<(int, List<int>)> _readBody(
    http.StreamedResponse response,
    int? maxBytes,
  ) async {
    if (maxBytes == null) {
      final full = await http.Response.fromStream(response);
      return (full.statusCode, full.bodyBytes);
    }
    final declared = response.contentLength;
    if (declared != null && declared > maxBytes) {
      throw const FormatException('Response body too large');
    }
    final bytes = <int>[];
    await for (final chunk in response.stream) {
      bytes.addAll(chunk);
      // Leaving the loop cancels the stream subscription.
      if (bytes.length > maxBytes) {
        throw const FormatException('Response body too large');
      }
    }
    return (response.statusCode, bytes);
  }
}
