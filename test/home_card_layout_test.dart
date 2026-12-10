import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keepr/models/wallet.dart';
import 'package:keepr/theme/app_theme.dart';
import 'package:keepr/utils/totals.dart';
import 'package:keepr/widgets/home_card.dart';

void main() {
  for (final width in [320.0, 390.0, 800.0]) {
    testWidgets(
      'wallet header fits width $width with large text and long names',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 900);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(1.3)),
              child: child!,
            ),
            home: Scaffold(
              body: Align(
                alignment: Alignment.topCenter,
                child: HomeCard(
                  wallets: [
                    Wallet(
                      id: 1,
                      name: 'Our family shared expenses and savings wallet',
                      icon: 'wallet',
                      isGroup: true,
                      memberCount: 4,
                    ),
                  ],
                  selectedId: 1,
                  onChanged: (_) {},
                  totals: const Totals(
                    income: 99999999900,
                    expenses: 12345678900,
                  ),
                  hidden: false,
                  onToggleHidden: () {},
                ),
              ),
            ),
          ),
        );
        expect(
          find.text('Our family shared expenses and savings wallet'),
          findsOneWidget,
        );
        // Flutter reports rendering errors as test failures; do not suppress them.
      },
    );
  }
}
