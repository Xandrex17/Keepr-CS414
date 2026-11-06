import 'package:flutter/material.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 88), // room for the FAB
      children: const [
        Placeholder(fallbackHeight: 190), // BalanceCard goes here
        SizedBox(height: 24),
        Text('Expense history'),
        // transaction tiles go here
      ],
    );
  }
}