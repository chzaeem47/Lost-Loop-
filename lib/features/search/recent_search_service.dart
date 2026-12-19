import 'package:sqflite/sqflite.dart';

class RecentSearchService {
  static final RecentSearchService instance = RecentSearchService._();
  RecentSearchService._();
  static const int maxEntries = 10;
  Future<Database>? _opening;

  Future<Database> get _database async {
    final pending = _opening ??= _open();
    try {
      return await pending;
    } catch (_) {
      if (identical(_opening, pending)) _opening = null;
      rethrow;
    }
  }

  Future<Database> _open() async {
    final directory = await getDatabasesPath();
    return openDatabase('$directory/lostloop_recent_searches.db',
        version: 1,
        onCreate: (db, version) async {
          await db.execute('CREATE TABLE recent_searches (id INTEGER PRIMARY KEY AUTOINCREMENT, uid TEXT NOT NULL, normalized TEXT NOT NULL, query TEXT NOT NULL, UNIQUE(uid, normalized))');
        });
  }

  Future<List<String>> load(String uid) async {
    final db = await _database;
    final rows = await db.query('recent_searches', columns: ['query'],
        where: 'uid = ?', whereArgs: [uid], orderBy: 'id DESC', limit: maxEntries);
    return rows.map((row) => row['query'] as String).toList();
  }

  Future<void> save(String uid, String query, String normalized) async {
    final text = query.trim();
    if (text.isEmpty || normalized.isEmpty || text.length > 200) return;
    final db = await _database;
    await db.transaction((txn) async {
      await txn.delete('recent_searches', where: 'uid = ? AND normalized = ?', whereArgs: [uid, normalized]);
      await txn.insert('recent_searches', {'uid': uid, 'normalized': normalized, 'query': text});
      await txn.rawDelete('DELETE FROM recent_searches WHERE uid = ? AND id NOT IN (SELECT id FROM recent_searches WHERE uid = ? ORDER BY id DESC LIMIT ?)', [uid, uid, maxEntries]);
    });
  }

  Future<void> remove(String uid, String query) async {
    final db = await _database;
    await db.delete('recent_searches', where: 'uid = ? AND query = ?', whereArgs: [uid, query]);
  }

  Future<void> clear(String uid) async {
    final db = await _database;
    await db.delete('recent_searches', where: 'uid = ?', whereArgs: [uid]);
  }
}
