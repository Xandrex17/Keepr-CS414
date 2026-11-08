import 'package:flutter/material.dart';

class ExpenseRow extends StatelessWidget {
  const new({
    super.key,
    required this.name,
    required this.date,
    required this.amount,
    required this.typeLabel,
    required this.isExpense,
  });

  final String name;
  final String date;
  final String amount;
  final String typeLabel;
  final bool isExpense;

  @override
  Widget build(BuildContext context) {
    final amountColor =
    isExpense ? const Color(0xFFC62828) : const Color(0xFF2E7D32);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Left side for name and date
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.black,
                    ),
                  ),
                  Text(
                    date,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF757575),
                    ),
                  ),
                ],
              ),

              // Right side for amount and type
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    amount,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: amountColor,
                    ),
                  ),
                  Text(
                    typeLabel,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF757575),
                    ),
                  ),
                ],
              ),
            ],
          )
        ),
        const Divider(height: 1, thickness: 1, color: Color(0xFFE0E0E0)),
      ],
    );
  }
}