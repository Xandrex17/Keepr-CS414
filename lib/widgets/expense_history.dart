import 'package:flutter/material.dart';
import 'package:keepr/models/tx.dart';
import 'package:keepr/widgets/expense_row.dart';

class ExpenseHistory extends StatelessWidget {
  const ExpenseHistory({super.key, required this.entries, this.onTapEntry});

  final List<Tx> entries;
  final ValueChanged<Tx>? onTapEntry;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias, // clips rows at the rounded corners
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Expense History',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
              ),
              Expanded(
                child: entries.isEmpty
                    ? const _EmptyState()
                    : ListView.builder(
                        physics: BouncingScrollPhysics(
                          parent: AlwaysScrollableScrollPhysics(),
                        ),
                        padding: const EdgeInsets.only(top: 8, bottom: 88),
                        itemCount: entries.length,
                        itemBuilder: (context, i) {
                          final tx = entries[i];
                          return ExpenseRow(
                            tx: tx,
                            onTap: onTapEntry == null
                                ? null
                                : () => onTapEntry!(tx),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.receipt_long_outlined, size: 40, color: Color(0xFFBDBDBD)),
          SizedBox(height: 12),
          Text(
            'No Transaction yet',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Color(0xFF757575),
            ),
          ),
          SizedBox(height: 4),
          Text(
            'Tap + to add your first',
            style: TextStyle(fontSize: 14, color: Color(0xFF9E9E9E)),
          ),
        ],
      ),
    );
  }
}
