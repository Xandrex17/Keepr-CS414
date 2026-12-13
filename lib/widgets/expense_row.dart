import 'package:flutter/material.dart';
import 'package:keepr/models/tx.dart';
import 'package:keepr/theme/app_theme.dart';
import 'package:keepr/utils/category_style.dart';
import 'package:keepr/utils/format.dart';
import 'package:keepr/utils/category_tags.dart';
import 'package:keepr/widgets/ai_widgets.dart';

class ExpenseRow extends StatelessWidget {
  const ExpenseRow({super.key, required this.tx, this.onTap});

  final Tx tx;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final amountColor = tx.isExpense
        ? colors.negativeAmountColor
        : colors.incomeColor;
    final sign = tx.isExpense ? '-' : '+';
    final category = tx.isExpense ? categoryFromName(tx.name) : null;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: KeeprCard(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            tx.isExpense
                ? CategoryIcon(category)
                : Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: colors.incomeColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.south_west_rounded,
                      size: 20,
                      color: colors.incomeColor,
                    ),
                  ),
            const SizedBox(width: 12),
            // Name, then category pill (or type) and date
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    category == null ? tx.name : stripCategoryTags(tx.name),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: colors.primaryTextColor,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (category != null)
                        StatusPill(
                          key: const ValueKey('expense-category'),
                          label: category,
                          color: categoryStyle(category).color,
                        ),
                      Text(
                        formatDay(tx.createdAt),
                        style: TextStyle(
                          fontSize: 13,
                          color: colors.secondaryTextColor,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 120),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      '$sign${formatPeso(tx.amount)}',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: amountColor,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    tx.typeLabel,
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.secondaryTextColor,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
