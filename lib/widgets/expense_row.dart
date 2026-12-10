import 'package:flutter/material.dart';
import 'package:keepr/models/tx.dart';
import 'package:keepr/theme/app_theme.dart';
import 'package:keepr/utils/format.dart';

class ExpenseRow extends StatelessWidget {
  const ExpenseRow({super.key, required this.tx, this.onTap});

  final Tx tx;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final amountColor = tx.isExpense
        ? context.appColors.negativeAmountColor
        : context.appColors.incomeColor;
    final sign = tx.isExpense ? '-' : '+';

    return InkWell(
      onTap: onTap,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Left side: name and date
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tx.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: context.appColors.primaryTextColor,
                        ),
                      ),
                      Text(
                        formatDay(tx.createdAt),
                        style: TextStyle(
                          fontSize: 14,
                          color: context.appColors.secondaryTextColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),

                // Right side: amount and type
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '$sign${formatPeso(tx.amount)}',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: amountColor,
                      ),
                    ),
                    Text(
                      tx.typeLabel,
                      style: TextStyle(
                        fontSize: 14,
                        color: context.appColors.secondaryTextColor,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Divider(
            height: 1,
            thickness: 1,
            color: context.appColors.dividerColor,
          ),
        ],
      ),
    );
  }
}
