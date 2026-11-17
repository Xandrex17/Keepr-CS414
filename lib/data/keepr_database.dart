import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:keepr/models/tx.dart';
import 'package:keepr/models/wallet.dart';

class KeeprDatabase {
  KeeprDatabase._(this._db);

  final Database _db;

  static Future<KeeprDatabase> open() async {
    final path = join(await getDatabasesPath(), 'keepr.db');

    final db = await openDatabase(
      path,
      version: 1,
      // SQLite ignores foreign keys unless this is switched on.
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE wallets (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            icon TEXT NOT NULL,
            color INTEGER NOT NULL,
            is_group INTEGER NOT NULL DEFAULT 0,
            member_count INTEGER NOT NULL DEFAULT 1
          )''');
        await db.execute('''
          CREATE TABLE transactions (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            wallet_id INTEGER NOT NULL
              REFERENCES wallets(id) ON DELETE CASCADE,
            name TEXT NOT NULL,
            amount INTEGER NOT NULL CHECK (amount > 0),
            type INTEGER NOT NULL CHECK (type IN (0, 1)),
            created_at INTEGER NOT NULL
          )''');
        await db.execute(
          'CREATE INDEX idx_tx_wallet ON transactions(wallet_id)',
        );
      },
    );
    return KeeprDatabase._(db);
  }

  // ---------- Reading ----------

  Future<List<Wallet>> wallets() async =>
      (await _db.query('wallets', orderBy: 'id')).map(Wallet.fromMap).toList();

  Future<List<Tx>> transactions() async =>
      (await _db.query('transactions')).map(Tx.fromMap).toList();

  // ---------- Wallets ----------

  /// Returns the new row's id.
  Future<int> insertWallet(Wallet w) => _db.insert('wallets', w.toMap());

  Future<void> updateWallet(Wallet w) =>
      _db.update('wallets', w.toMap(), where: 'id = ?', whereArgs: [w.id]);

  /// Its entries go with it (ON DELETE CASCADE).
  Future<void> deleteWallet(int id) =>
      _db.delete('wallets', where: 'id = ?', whereArgs: [id]);

  Future<void> deleteTransactionsOf(int walletId) =>
      _db.delete('transactions', where: 'wallet_id = ?', whereArgs: [walletId]);

  // ---------- Transactions ----------

  /// Returns the new row's id.
  Future<int> insertTransaction(Tx t) => _db.insert('transactions', t.toMap());

  Future<void> updateTransaction(Tx t) =>
      _db.update('transactions', t.toMap(), where: 'id = ?', whereArgs: [t.id]);

  Future<void> deleteTransaction(int id) =>
      _db.delete('transactions', where: 'id = ?', whereArgs: [id]);

  /// For Undo: puts a deleted entry back with its original id.
  Future<void> restoreTransaction(Tx t) => _db.insert('transactions', {
    'id': t.id,
    ...t.toMap(),
  }, conflictAlgorithm: ConflictAlgorithm.ignore);
}
