import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:keepr/services/api_health_check.dart';

void main() {
  test(
    'reports ready only for successful loaded-model health responses',
    () async {
      final client = MockClient((request) async {
        expect(request.url, Uri.parse('https://example.test/health'));
        return http.Response('{"status":"ok","model_loaded":true}', 200);
      });
      addTearDown(client.close);
      expect(
        await checkApiHealth(
          client: client,
          baseUri: Uri.parse('https://example.test/'),
        ),
        isTrue,
      );
    },
  );

  test(
    'unavailable, malformed and degraded responses allow a false fallback',
    () async {
      for (final response in [
        http.Response('Unavailable', 503),
        http.Response('not JSON', 200),
        http.Response('{"status":"ok","model_loaded":false}', 200),
        http.Response('[]', 200),
      ]) {
        final client = MockClient((_) async => response);
        expect(await checkApiHealth(client: client), isFalse);
        client.close();
      }
    },
  );

  test(
    'network loss and timeout return false rather than escaping to the UI',
    () async {
      final offline = MockClient(
        (_) async => throw http.ClientException('offline'),
      );
      expect(await checkApiHealth(client: offline), isFalse);
      offline.close();
      final pending = Completer<http.Response>();
      final slow = MockClient((_) => pending.future);
      expect(
        await checkApiHealth(
          client: slow,
          timeout: const Duration(milliseconds: 5),
        ),
        isFalse,
      );
      pending.complete(
        http.Response('{"status":"ok","model_loaded":true}', 200),
      );
      slow.close();
    },
  );
}
