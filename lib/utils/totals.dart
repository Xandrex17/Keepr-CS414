import 'package:keepr/models/tx.dart';

class Totals {
  const Totals({
    required this.income,
    required this.expenses
  });

  final int income;
  final int expenses;
  
  int get balance => income - expenses;
}

Totals totalsOf(List<Tx> entries) {
  var income = 0;
  var expenses = 0;

  for (final t in entries){
    if (t.isExpense){
      expenses += t.amount;
    } else {
      income += t.amount;
    }
  }
  return Totals(income: income, expenses: expenses);
}