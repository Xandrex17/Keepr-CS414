import 'package:flutter/material.dart';
import 'package:keepr/widgets/home_card.dart';
import 'package:keepr/widgets/expense_history.dart';
import 'package:keepr/models/tx.dart';
import 'package:keepr/models/wallet.dart';
import 'package:keepr/utils/totals.dart';

const _wallets = [
  Wallet(id: 1, name: 'Personal', icon: 'wallet'),
  Wallet(id: 2, name: 'School', icon: 'school'),
  Wallet(id: 3, name: 'Trip fund', icon: 'group', isGroup: true, memberCount: 4),
];

final _sampleEntries = [
  Tx(id: 1, walletId: 1, name: 'Foods', amount: 5000,
     type: TxType.expense, createdAt: DateTime(2026, 10, 30)),
  Tx(id: 2, walletId: 1, name: 'Allowance', amount: 150000,
     type: TxType.income, createdAt: DateTime(2026, 10, 30)),
  Tx(id: 3, walletId: 2, name: 'Grocery', amount: 15000,
     type: TxType.expense, createdAt: DateTime(2026, 10, 29)),
  
  // add a few more of your own
];

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();

}

class _HomeScreenState extends State<HomeScreen> {
  int? _selectedId;

  @override
  Widget build(BuildContext context) {

    final visible = _selectedId == null
      ? _sampleEntries
      : _sampleEntries.where((t) => t.walletId == _selectedId).toList();

      final totals = totalsOf(visible);

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          HomeCard(
            wallets: _wallets,
            selectedId: _selectedId,
            totals: totals,
            onChanged: (id) => setState(() => _selectedId = id),
          ),
          const SizedBox(height: 16),
          Expanded(child: ExpenseHistory(entries: visible)),
        ],
      ),
    );
  }
}


