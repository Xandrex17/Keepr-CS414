import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:keepr/data/keepr_database.dart';
import 'package:keepr/models/tx.dart';
import 'package:keepr/models/wallet.dart';
import 'package:keepr/utils/totals.dart';

class KeeprState extends ChangeNotifier {
  KeeprState(this._prefs, this._db);

  static const _selectedKey = 'selectedWalletId';

  final SharedPreferences _prefs;
  final KeeprDatabase _db;

  final List<Wallet> _wallets = [];
  final List<Tx> _transactions = [];
  int? _selectedId; // null = All Wallets

  static const _hiddenKey = 'balanceHidden';
  bool _balanceHidden = false;
  bool get balanceHidden => _balanceHidden;

  void toggleBalanceHidden() {
    _balanceHidden = !_balanceHidden;
    _prefs.setBool(_hiddenKey, _balanceHidden);
    notifyListeners();
  }

  /// Reads everything from the database. Call once, before runApp.
  Future<void> load() async {
    _balanceHidden = _prefs.getBool(_hiddenKey) ?? false;
    _wallets
      ..clear()
      ..addAll(await _db.wallets());
    _transactions
      ..clear()
      ..addAll(await _db.transactions());

    // Restore the last selection, if that wallet still exists.
    final saved = _prefs.getInt(_selectedKey);
    if (saved != null) {
      if (_wallets.any((w) => w.id == saved)) {
        _selectedId = saved;
      } else {
        _prefs.remove(_selectedKey); // stale: don't let it match a new wallet later
      }
    }
  }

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

  bool nameTaken(String name, {int? exceptId}) {
    final n = name.trim().toLowerCase();
    return _wallets.any(
      (w) => w.id != exceptId && w.name.trim().toLowerCase() == n,
    );
  }

  // ---------- Selection ----------

  void select(int? id) {
    _selectedId = id;
    if (id == null) {
      _prefs.remove(_selectedKey);
    } else {
      _prefs.setInt(_selectedKey, id);
    }
    notifyListeners();
  }

  // ---------- Transactions ----------

  Future<void> addTransaction({
    required int walletId,
    required String name,
    required int amount,
    required TxType type,
    required DateTime createdAt,
  }) async {
    // The database hands back the new id.
    final id = await _db.insertTransaction(Tx(
      id: 0,
      walletId: walletId,
      name: name,
      amount: amount,
      type: type,
      createdAt: createdAt,
    ));

    _transactions.add(Tx(
      id: id,
      walletId: walletId,
      name: name,
      amount: amount,
      type: type,
      createdAt: createdAt,
    ));
    notifyListeners();
  }

  Future<void> updateTransaction(
    int id, {
    required int walletId,
    required String name,
    required int amount,
    required TxType type,
    required DateTime createdAt,
  }) async {
    final updated = Tx(
      id: id,
      walletId: walletId,
      name: name,
      amount: amount,
      type: type,
      createdAt: createdAt,
    );
    await _db.updateTransaction(updated);

    final i = _transactions.indexWhere((t) => t.id == id);
    if (i == -1) return;
    _transactions[i] = updated;
    notifyListeners();
  }

  Future<void> deleteTransaction(int id) async {
    await _db.deleteTransaction(id);
    _transactions.removeWhere((t) => t.id == id);
    notifyListeners();
  }

  Future<void> restoreTransaction(Tx tx) async {
    if (_transactions.any((t) => t.id == tx.id)) return; // already there
    await _db.restoreTransaction(tx);
    _transactions.add(tx);
    notifyListeners();
  }

  // ---------- Wallets ----------

  Future<void> addWallet({
    required String name,
    required String icon,
    required Color color,
    required bool isGroup,
    required int memberCount,
  }) async {
    final members = isGroup ? memberCount : 1;

    final id = await _db.insertWallet(Wallet(
      id: 0,
      name: name,
      icon: icon,
      isGroup: isGroup,
      memberCount: members,
      walletColor: color,
    ));

    _wallets.add(Wallet(
      id: id,
      name: name,
      icon: icon,
      isGroup: isGroup,
      memberCount: members,
      walletColor: color,
    ));
    notifyListeners();
  }

  Future<void> updateWallet(
    int id, {
    required String name,
    required String icon,
    required Color color,
    required bool isGroup,
    required int memberCount,
  }) async {
    final updated = Wallet(
      id: id,
      name: name,
      icon: icon,
      isGroup: isGroup,
      memberCount: isGroup ? memberCount : 1,
      walletColor: color,
    );
    await _db.updateWallet(updated);

    final i = _wallets.indexWhere((w) => w.id == id);
    if (i == -1) return;
    _wallets[i] = updated;
    notifyListeners();
  }

  // Remove every entry of the wallet but keep the wallet itself.
  Future<void> resetWallet(int id) async {
    await _db.deleteTransactionsOf(id);
    _transactions.removeWhere((t) => t.walletId == id);
    notifyListeners();
  }

  // Remove the wallet and all of its entries.
  Future<void> deleteWallet(int id) async {
    await _db.deleteWallet(id); // its entries go too (ON DELETE CASCADE)
    _transactions.removeWhere((t) => t.walletId == id);
    _wallets.removeWhere((w) => w.id == id);

    if (_selectedId == id) {
      _selectedId = null;
      _prefs.remove(_selectedKey);
    }
    notifyListeners();
  }
}