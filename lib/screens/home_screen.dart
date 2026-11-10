import 'package:flutter/material.dart';
import 'package:keepr/widgets/home_card.dart';
import 'package:keepr/widgets/expense_history.dart';

const _sampleEntries = [
  SampleEntry(name: 'Transport', date: 'October 30', amount: '-1500.00', typeLabel: 'Expenses', isExpense: true),
  SampleEntry(name: 'Transport', date: 'October 30', amount: '-20.00', typeLabel: 'Expenses', isExpense: true),
  SampleEntry(name: 'Allowance', date: 'October 30', amount: '+1,500.00', typeLabel: 'Income', isExpense: false),
  SampleEntry(name: 'Grocery', date: 'October 29', amount: '-150.00', typeLabel: 'Expenses', isExpense: true),
  SampleEntry(name: 'Foods', date: 'October 29', amount: '-50.00', typeLabel: 'Expenses', isExpense: true),
  SampleEntry(name: 'Exams', date: 'October 28', amount: '-5.00', typeLabel: 'Expenses', isExpense: true),
  SampleEntry(name: 'Transport', date: 'October 28', amount: '-20.00', typeLabel: 'Expenses', isExpense: true),
  SampleEntry(name: 'Foods', date: 'October 27', amount: '-50.00', typeLabel: 'Expenses', isExpense: true),
  SampleEntry(name: 'Transport', date: 'October 27', amount: '-15.00', typeLabel: 'Expenses', isExpense: true),
  SampleEntry(name: 'Foods', date: 'October 26', amount: '-50.00', typeLabel: 'Expenses', isExpense: true),
];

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
          Expanded(child: ExpenseHistory(entries: const[])),
        ],
      ),
    );
  }
}


