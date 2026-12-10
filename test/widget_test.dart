import 'package:flutter_test/flutter_test.dart';
import 'package:keepr/main.dart';
import 'package:keepr/data/keepr_database.dart';
import 'package:keepr/state/keepr_state.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Startup rendering reads the already-loaded in-memory state. Any database
// operation here is unexpected; persistence has separate responsibilities.
class _UnusedDatabase implements KeeprDatabase {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnsupportedError(
    'Unexpected database access: ${invocation.memberName}',
  );
}

void main() {
  testWidgets('App starts', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final state = KeeprState(prefs, _UnusedDatabase());
    await tester.pumpWidget(
      ChangeNotifierProvider(create: (_) => state, child: const KeeprApp()),
    );
    expect(find.text('Keepr'), findsOneWidget);
  });
}
