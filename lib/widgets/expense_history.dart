import 'package:flutter/material.dart';
import 'package:keepr/widgets/expense_row.dart';
import 'package:keepr/models/tx.dart';

class ExpenseHistory extends StatelessWidget {
  const new({super.key, required this.entries});

  final List<Tx> entries;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 0),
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
                      padding: const EdgeInsets.only(top: 8, bottom: 66),
                      itemCount: entries.length,
                      itemBuilder: (context, i) {
                        return ExpenseRow(
                          tx: entries[i]
                        );
                      },
                    ),
            ),
          ],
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

