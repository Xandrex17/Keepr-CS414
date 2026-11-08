import 'package:flutter_test/flutter_test.dart';
import 'package:keepr/main.dart';

void main() {
  testWidgets('App starts', (tester) async {
    await tester.pumpWidget(const KeeprApp());
    expect(find.text('Keepr'), findsOneWidget);
  });
}