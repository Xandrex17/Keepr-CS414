import 'package:flutter/material.dart';
import 'package:keepr/models/tx.dart';
import 'package:keepr/theme/app_theme.dart';
import 'package:keepr/widgets/expense_row.dart';

class ExpenseHistory extends StatelessWidget {
  const ExpenseHistory({super.key, required this.entries, this.onTapEntry});

  final List<Tx> entries;
  final ValueChanged<Tx>? onTapEntry;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Expense History',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 20,
                        color: colors.primaryTextColor,
                      ),
                    ),
                    if (entries.isNotEmpty)
                      Text(
                        'Tap an entry to edit it',
                        style: TextStyle(
                          fontSize: 13,
                          color: colors.secondaryTextColor,
                        ),
                      ),
                  ],
                ),
              ),
              if (entries.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colors.highlightColor,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${entries.length}',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: colors.primaryTextColor,
                    ),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: entries.isEmpty
              ? const _EmptyState()
              : ListView.builder(
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  padding: const EdgeInsets.only(bottom: 88),
                  itemCount: entries.length,
                  itemBuilder: (context, i) {
                    final tx = entries[i];
                    return ExpenseRow(
                      tx: tx,
                      onTap: onTapEntry == null ? null : () => onTapEntry!(tx),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.receipt_long_outlined,
            size: 40,
            color: context.appColors.disabledIconColor,
          ),
          SizedBox(height: 12),
          Text(
            'No Transaction yet',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: context.appColors.secondaryTextColor,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'Tap + to add your first',
            style: TextStyle(
              fontSize: 14,
              color: context.appColors.tertiaryTextColor,
            ),
          ),
        ],
      ),
    );
  }
}
