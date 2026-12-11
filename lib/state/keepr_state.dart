import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:keepr/data/keepr_database.dart';
import 'package:keepr/models/tx.dart';
import 'package:keepr/models/wallet.dart';
import 'package:keepr/utils/totals.dart';
import 'package:keepr/services/category_memory.dart';
import 'package:keepr/utils/category_tags.dart';

class KeeprState extends ChangeNotifier {
  KeeprState(this._prefs, this._db);

  static const _selectedKey = 'selectedWalletId';
  static const _lastEntryWalletKey = 'lastEntryWalletId';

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
  List<Tx> get transactions => List.unmodifiable(_transactions);
  int? get selectedId => _selectedId;

  int? get preferredEntryWalletId {
    final preferred = _selectedId ?? _prefs.getInt(_lastEntryWalletKey);
    if (_wallets.any((wallet) => wallet.id == preferred)) return preferred;
    return _wallets.isEmpty ? null : _wallets.first.id;
  }

  Future<void> _rememberEntryWallet(int walletId) async {
    try {
      await _prefs.setInt(_lastEntryWalletKey, walletId);
    } catch (_) {
      // Entry persistence already succeeded; this optional preference can fail.
    }
  }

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
    bool rememberCategory = false,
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
    if (rememberCategory && type == TxType.expense) {
      final category = categoryFromName(name);
      if (category != null) {
        await CategoryMemory(preferences: _prefs).remember(name, category);
      }
    }
    await _rememberEntryWallet(walletId);
    notifyListeners();
  }

  Future<void> updateTransaction(
    int id, {
    required int walletId,
    required String name,
    required int amount,
    required TxType type,
    required DateTime createdAt,
    bool rememberCategory = false,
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
    if (rememberCategory && type == TxType.expense) {
      final category = categoryFromName(name);
      if (category != null) {
        await CategoryMemory(preferences: _prefs).remember(name, category);
      }
    }
    await _rememberEntryWallet(walletId);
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