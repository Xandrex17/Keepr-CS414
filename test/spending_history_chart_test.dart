import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keepr/theme/app_theme.dart';
import 'package:keepr/widgets/ai_widgets.dart';

void main() {
  testWidgets('history chart keeps the full-history median in view', (
    tester,
  ) async {
    final history = [...List.filled(12, 15000), ...List.filled(13, 60000)];

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Center(
          child: SizedBox(
            width: 220,
            child: SpendingHistoryChart(
              newestFirst: history,
              current: 22500,
              highlight: Colors.indigo,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final chart = find.descendant(
      of: find.byType(SpendingHistoryChart),
      matching: find.byType(CustomPaint),
    );
    final height = tester.getSize(chart).height;

    expect(
      chart,
      paints..something((method, arguments) {
        if (method != #drawLine) return false;
        final from = arguments[0] as Offset;
        final to = arguments[1] as Offset;
        return from.dy == to.dy && from.dy >= 0 && from.dy <= height;
      }),
    );
  });
}
