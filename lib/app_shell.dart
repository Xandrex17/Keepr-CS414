import 'package:flutter/material.dart';
import 'package:keepr/theme/app_theme.dart';

import 'screens/home_screen.dart';
import 'screens/wallets_screen.dart';

import 'package:keepr/widgets/insights_sheet.dart';
import 'package:keepr/widgets/transaction_form.dart';
import 'package:provider/provider.dart';
import 'package:keepr/state/keepr_state.dart';
import 'package:keepr/utils/snack.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  static const _screens = [HomeScreen(), WalletsScreen()];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_index == 0 ? 'Keepr' : 'Wallets'),
        actions: [
          if (_index == 0)
            IconButton(
              key: const ValueKey('insights-action'),
              tooltip: 'Insights',
              icon: const Icon(Icons.insights_outlined),
              onPressed: () => showInsightsSheet(context),
            ),
        ],
      ),
      body: IndexedStack(index: _index, children: _screens),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          if (_index == 1) {
            createWallet(context);
            return;
          }

          final state = context.read<KeeprState>();
          final messenger = ScaffoldMessenger.of(context);

          if (_index == 0 && state.wallets.isEmpty) {
            showKeeprSnack(
              messenger,
              'Create a wallet first',
              actionLabel: 'Create',
              onAction: () => createWallet(context),
            );
            return;
          }

          final input = await showTransactionForm(
            context,
            wallets: state.wallets,
            transactions: state.transactions,
            initialWalletId: state.preferredEntryWalletId,
          );
          if (input == null) return;

          await state.addTransaction(
            walletId: input.walletId,
            name: input.name,
            amount: input.amount,
            type: input.type,
            createdAt: input.createdAt,
            rememberCategory: input.rememberCategory,
          );
          showKeeprSnack(
            messenger,
            'Added to ${state.walletName(input.walletId)}',
          );
        },
        child: const Icon(Icons.add),
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: context.appColors.bottomBarColor,
        indicatorColor: context.appColors.primaryColor,
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          NavigationDestination(
            icon: Icon(
              Icons.home_rounded,
              color: context.appColors.primaryColor,
            ),
            selectedIcon: Icon(
              Icons.home_rounded,
              color: context.appColors.surfaceColor,
            ),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Image.asset(
              'assets/Icons/icon_not_selected.png',
              width: 24,
              height: 24,
            ),
            selectedIcon: Image.asset(
              'assets/Icons/icon_selected.png',
              width: 24,
              height: 24,
            ),
            label: 'Wallets',
          ),
        ],
      ),
    );
  }
}
