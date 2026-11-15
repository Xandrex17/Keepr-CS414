import 'package:flutter/material.dart';
import 'package:keepr/models/tx.dart';
import 'package:keepr/models/wallet.dart';
import 'package:keepr/utils/totals.dart';


class KeeprState extends ChangeNotifier {
  // Sample data for now. The database replaces this later.
  final List<Wallet> _wallets = [
    const Wallet(id: 1, name: 'Personal', icon: 'wallet'),
    const Wallet(
      id: 2,
      name: 'School',
      icon: 'school',
      walletColor: Color(0xFFFFE0B2),
    ),
    const Wallet(
      id: 3,
      name: 'Trip fund',
      icon: 'group',
      isGroup: true,
      memberCount: 4,
      walletColor: Color(0xFFB2DFDB),
    ),
  ];

  final List<Tx> _transactions = [
    Tx(
      id: 1,
      walletId: 1,
      name: 'Foods',
      amount: 5000,
      type: TxType.expense,
      createdAt: DateTime(2026, 10, 30),
    ),
    Tx(
      id: 2,
      walletId: 1,
      name: 'Allowance',
      amount: 150000,
      type: TxType.income,
      createdAt: DateTime(2026, 10, 30),
    ),
    Tx(
      id: 3,
      walletId: 2,
      name: 'Grocery',
      amount: 15000,
      type: TxType.expense,
      createdAt: DateTime(2026, 10, 29),
    ),
    Tx(
      id: 10,
      walletId: 3,
      name: 'Contributions',
      amount: 600000,
      type: TxType.income,
      createdAt: DateTime(2026, 10, 28),
    ),
    Tx(
      id: 11,
      walletId: 3,
      name: 'Hotel deposit',
      amount: 100000,
      type: TxType.expense,
      createdAt: DateTime(2026, 10, 29),
    ),
  ];

  int? _selectedId; // null = All Wallets

  // What the screens can read
  List<Wallet> get wallets => List.unmodifiable(_wallets);
  int? get selectedId => _selectedId;

  // Entries for the selected wallet, newest first
  List<Tx> get visible {
    final list = _selectedId == null
        ? List.of(_transactions)
        : _transactions.where((t) => t.walletId == _selectedId).toList();

    list.sort((a, b) {
      final byDate = b.createdAt.compareTo(a.createdAt);
      return byDate != 0 ? byDate : b.id.compareTo(a.id);
    });
    return list;
  }

  Totals get totals => totalsOf(visible);

  // The only ways to change the data
  void select(int? id) {
    _selectedId = id;
    notifyListeners(); // every widget watching rebuilds
  }

  void addTransaction({
    required int walletId,
    required String name,
    required int amount,
    required TxType type,
    required DateTime createdAt,
  }) {
    // Temporary id: one higher than the largest. The database assigns it later.
    final nextId =
        _transactions.fold<int>(0, (m, t) => t.id > m ? t.id : m) + 1;

    _transactions.add(
      Tx(
        id: nextId,
        walletId: walletId,
        name: name,
        amount: amount,
        type: type,
        createdAt: createdAt,
      ),
    );
    notifyListeners();
  }

  void updateTransaction(
    int id, {
    required int walletId,
    required String name,
    required int amount,
    required TxType type,
    required DateTime createdAt,
  }) {
    final i = _transactions.indexWhere((t) => t.id == id);
    if (i == -1) return;

    _transactions[i] = Tx(
      id: id,
      walletId: walletId,
      name: name,
      amount: amount,
      type: type,
      createdAt: createdAt,
    );
    notifyListeners();
  }

  void deleteTransaction(int id) {
    _transactions.removeWhere((t) => t.id == id);
    notifyListeners();
  }
}
