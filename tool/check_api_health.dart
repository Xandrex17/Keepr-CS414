import 'dart:io';

import 'package:keepr/config/api_config.dart';
import 'package:keepr/services/api_health_check.dart';

Future<void> main() async {
  // Diagnostic only: allow a sleeping Render service time to wake. Interactive
  // callers retain the health probe's three-second default and local fallback.
  final reachable = await checkApiHealth(timeout: const Duration(seconds: 90));
  stdout.writeln(
    '${reachable ? 'PASS' : 'FAIL'}: ${keeprApiBaseUri.resolve('health')}',
  );
  if (!reachable) exitCode = 1;
}
