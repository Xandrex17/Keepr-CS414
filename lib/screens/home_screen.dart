import 'package:flutter/material.dart';
import 'package:keepr/widgets/home_card.dart';
import 'package:keepr/widgets/expense_history.dart';


class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();

}

class _HomeScreenState extends State<HomeScreen> {
  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          HomeCard(
            selected: _selected,
            onChanged: (i) => setState(() => _selected = i),
          ),
          const SizedBox(height: 16),
          Expanded(child: ExpenseHistory(entries: const [])),
        ],
      ),
    );
  }
}


