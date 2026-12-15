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
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: IconButton(
                key: const ValueKey('insights-action'),
                tooltip: 'Insights',
                style: IconButton.styleFrom(
                  backgroundColor: context.appColors.surfaceColor,
                  side: BorderSide(color: context.appColors.dividerColor),
                ),
                icon: Icon(
                  Icons.insights_outlined,
                  color: context.appColors.primaryColor,
                ),
                onPressed: () => showInsightsSheet(context),
              ),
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: const Icon(Icons.add),
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: context.appColors.bottomBarColor,
        surfaceTintColor: Colors.transparent,
        indicatorColor: context.appColors.highlightColor,
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          NavigationDestination(
            icon: Icon(
              Icons.home_outlined,
              color: context.appColors.secondaryTextColor,
            ),
            selectedIcon: Icon(
              Icons.home_rounded,
              color: context.appColors.primaryColor,
            ),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(
              Icons.account_balance_wallet_outlined,
              color: context.appColors.secondaryTextColor,
            ),
            selectedIcon: Icon(
              Icons.account_balance_wallet_rounded,
              color: context.appColors.primaryColor,
            ),
            label: 'Wallets',
          ),
        ],
      ),
    );
  }
}
