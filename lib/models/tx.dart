enum TxType {expense, income}

class Tx {
  const Tx({
    required this.id,
    required this.walletId,
    required this.name,
    required this.amount,
    required this.type,
    required this.createdAt,
  });

  final int id;
  final int walletId;
  final String name;
  final int amount;
  final TxType type;
  final DateTime createdAt;

  bool get isExpense => type == TxType.expense;
  String get typeLabel => isExpense ? 'Expenses' : 'Income';

}