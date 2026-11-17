enum TxType { expense, income }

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

  factory Tx.fromMap(Map<String, Object?> m) => Tx(
    id: m['id'] as int,
    walletId: m['wallet_id'] as int,
    name: m['name'] as String,
    amount: m['amount'] as int,
    type: (m['type'] as int) == 1 ? TxType.income : TxType.expense,
    createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
  );

  Map<String, Object?> toMap() => {
    'wallet_id': walletId,
    'name': name,
    'amount': amount,
    'type': type == TxType.income ? 1 : 0,
    'created_at': createdAt.millisecondsSinceEpoch,
  };
}
