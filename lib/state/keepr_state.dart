import 'package:flutter/material.dart';
import 'package:keepr/models/tx.dart';
import 'package:keepr/models/wallet.dart';
import 'package:keepr/utils/totals.dart';

class KeeprState extends ChangeNotifier {
  // Sample data for now. The database replaces this later.
  final List<Wallet> _wallets = [
    const Wallet(id: 1, name: 'Personal', icon: 'wallet', walletColor: Color(0xFFB2DFDB)),
    const Wallet(id: 2, name: 'School', icon: 'school',
        walletColor: Color(0xFFFFE0B2)),
    const Wallet(id: 3, name: 'Trip fund', icon: 'group',
        isGroup: true, memberCount: 4, walletColor: Color(0xFFB2DFDB)),
    const Wallet(id: 4, name: 'Dorm Expenses', icon: 'calendar',
        walletColor: Color(0xFFF3C8E8)),
    const Wallet(id: 5, name: 'Groceries', icon: 'location',
        walletColor: Color(0xFFEEEBCD)),
  ];

  final List<Tx> _transactions = [
    Tx(id: 1, walletId: 1, name: 'Foods', amount: 5000,
        type: TxType.expense, createdAt: DateTime(2026, 10, 30)),
    Tx(id: 2, walletId: 1, name: 'Allowance', amount: 150000,
        type: TxType.income, createdAt: DateTime(2026, 10, 30)),
    Tx(id: 3, walletId: 2, name: 'Grocery', amount: 15000,
        type: TxType.expense, createdAt: DateTime(2026, 10, 29)),
    Tx(id: 10, walletId: 3, name: 'Contributions', amount: 600000,
        type: TxType.income, createdAt: DateTime(2026, 10, 28)),
    Tx(id: 11, walletId: 3, name: 'Hotel deposit', amount: 100000,
        type: TxType.expense, createdAt: DateTime(2026, 10, 29)),
    Tx(id: 12, walletId: 4, name: 'Allowance', amount: 500000,
        type: TxType.income, createdAt: DateTime(2026, 10, 27)),
    Tx(id: 13, walletId: 5, name: 'Budget', amount: 150000,
        type: TxType.income, createdAt: DateTime(2026, 10, 27)),
  ];

  int? _selectedId; // null = All Wallets

  // ---------- What the screens can read ----------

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

  // Totals and entry count for one specific wallet
  Totals totalsFor(int walletId) => totalsOf(
        _transactions.where((t) => t.walletId == walletId).toList(),
      );

  int entryCount(int walletId) =>
      _transactions.where((t) => t.walletId == walletId).length;

  String walletName(int id) {
    for (final w in _wallets) {
      if (w.id == id) return w.name;
    }
    return 'wallet';
  }

  // ---------- Selection ----------

  void select(int? id) {
    _selectedId = id;
    notifyListeners(); // every widget watching rebuilds
  }

  // ---------- Transactions ----------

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

    _transactions.add(Tx(
      id: nextId,
      walletId: walletId,
      name: name,
      amount: amount,
      type: type,
      createdAt: createdAt,
    ));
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

  void restoreTransaction(Tx tx) {
    if (_transactions.any((t) => t.id == tx.id)) return; // already there
    _transactions.add(tx);
    notifyListeners();
  }

  // ---------- Wallets ----------

  int _nextWalletId() =>
      _wallets.fold<int>(0, (m, w) => w.id > m ? w.id : m) + 1;

  void addWallet({
    required String name,
    required String icon,
    required Color color,
    required bool isGroup,
    required int memberCount,
  }) {
    _wallets.add(Wallet(
      id: _nextWalletId(),
      name: name,
      icon: icon,
      isGroup: isGroup,
      memberCount: isGroup ? memberCount : 1,
      walletColor: color,
    ));
    notifyListeners();
  }

  void updateWallet(
    int id, {
    required String name,
    required String icon,
    required Color color,
    required bool isGroup,
    required int memberCount,
  }) {
    final i = _wallets.indexWhere((w) => w.id == id);
    if (i == -1) return;

    _wallets[i] = Wallet(
      id: id,
      name: name,
      icon: icon,
      isGroup: isGroup,
      memberCount: isGroup ? memberCount : 1,
      walletColor: color,
    );
    notifyListeners();
  }

  // Remove every entry of the wallet but keep the wallet itself.
  void resetWallet(int id) {
    _transactions.removeWhere((t) => t.walletId == id);
    notifyListeners();
  }

  // Remove the wallet and all of its entries.
  void deleteWallet(int id) {
    _transactions.removeWhere((t) => t.walletId == id);
    _wallets.removeWhere((w) => w.id == id);
    if (_selectedId == id) _selectedId = null; // fall back to All Wallets
    notifyListeners();
  }
}