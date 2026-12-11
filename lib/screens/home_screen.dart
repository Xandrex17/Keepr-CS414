import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:keepr/models/tx.dart';
import 'package:keepr/state/keepr_state.dart';
import 'package:keepr/utils/snack.dart';
import 'package:keepr/widgets/expense_history.dart';
import 'package:keepr/widgets/home_card.dart';
import 'package:keepr/widgets/transaction_form.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  Future<void> _edit(BuildContext context, Tx tx) async {
    final state = context.read<KeeprState>();
    final messenger = ScaffoldMessenger.of(context);

    var deleteRequested = false;
    final input = await showTransactionForm(
      context,
      wallets: state.wallets,
      transactions: state.transactions,
      existing: tx,
      onDelete: () => deleteRequested = true,
    );

    if (deleteRequested) {
      await state.deleteTransaction(tx.id);
      showKeeprSnack(
        messenger,
        'Deleted "${tx.name}"',
        actionLabel: 'Undo',
        onAction: () => state.restoreTransaction(tx),
      );
      return;
    }

    if (input == null) return; // discarded

    await state.updateTransaction(
      tx.id,
      walletId: input.walletId,
      name: input.name,
      amount: input.amount,
      type: input.type,
      createdAt: input.createdAt,
      rememberCategory: input.rememberCategory,
    );

    final moved = input.walletId != tx.walletId;
    showKeeprSnack(
      messenger,
      moved ? 'Moved to ${state.walletName(input.walletId)}' : 'Changes saved',
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<KeeprState>();

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          HomeCard(
            wallets: state.wallets,
            selectedId: state.selectedId,
            totals: state.totals,
            onChanged: state.select,
            hidden: state.balanceHidden,
            onToggleHidden: state.toggleBalanceHidden,
          ),
          const SizedBox(height: 16),
          Expanded(
            child: ExpenseHistory(
              entries: state.visible,
              onTapEntry: (tx) => _edit(context, tx),
            ),
          ),
        ],
      ),
    );
  }
}
