import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'screens/wallets_screen.dart';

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
  int _index = 1;

  static const _screens = [HomeScreen(), WalletsScreen()];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_index == 0 ? 'Keepr' : 'Wallets')),
      body: IndexedStack(index: _index, children: _screens),
      floatingActionButton:
            FloatingActionButton(
              onPressed: () async {

                if (_index == 1) {
                  createWallet(context);
                  return;
                }
                
                final state = context.read<KeeprState>();
                final messenger = ScaffoldMessenger.of(context);

                final input = await showTransactionForm(
                  context,
                  wallets: state.wallets,
                  initialWalletId: state.selectedId,
                );
                if (input == null) return;

                state.addTransaction(
                  walletId: input.walletId,
                  name: input.name,
                  amount: input.amount,
                  type: input.type,
                  createdAt: input.createdAt,
                );
                showKeeprSnack(
                  messenger,
                  'Added to ${state.walletName(input.walletId)}',
                );
              },
              child: const Icon(Icons.add),
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: Icon(Icons.account_balance_wallet),
            label: 'Wallets',
          ),
        ],
      ),
    );
  }
}
