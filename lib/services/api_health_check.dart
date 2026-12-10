import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:keepr/config/api_config.dart';

/// A bounded readiness probe, never a prerequisite for local expense entry.
Future<bool> checkApiHealth({
  http.Client? client,
  Uri? baseUri,
  Duration timeout = const Duration(seconds: 3),
}) async {
  final connection = client ?? http.Client();
  try {
    final response = await connection
        .get((baseUri ?? keeprApiBaseUri).resolve('health'))
        .timeout(timeout);
    if (response.statusCode != 200) return false;
    final payload = jsonDecode(response.body);
    return payload is Map<String, dynamic> &&
        payload['status'] == 'ok' &&
        payload['model_loaded'] == true;
  } on Exception {
    return false;
  } finally {
    if (client == null) connection.close();
  }
}
