import '../models/refueling.dart';
import 'app_database.dart';

class RefuelingRepository {
  RefuelingRepository(this._database);

  final AppDatabase _database;

  Future<Refueling> create(Refueling refueling) async {
    if (refueling.id != null) {
      throw ArgumentError.value(
        refueling.id,
        'id',
        'Nowy wpis nie może mieć ID.',
      );
    }
    final db = await _database.database;
    final id = await db.insert('refuelings', refueling.toMap());
    return refueling.withId(id);
  }

  Future<List<Refueling>> getAll() async {
    final db = await _database.database;
    final rows = await db.query(
      'refuelings',
      orderBy: 'refueled_at_utc_ms DESC, id DESC',
    );
    return rows.map(Refueling.fromMap).toList();
  }

  /// Nieistniejący wpis zwraca null.
  Future<Refueling?> getById(int id) async {
    _requireId(id);
    final db = await _database.database;
    final rows = await db.query(
      'refuelings',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : Refueling.fromMap(rows.single);
  }

  /// Zwraca false, jeżeli wpis już nie istnieje; nie tworzy nowego wpisu.
  Future<bool> update(Refueling refueling) async {
    final id = _requireId(refueling.id);
    final db = await _database.database;
    final values = refueling.toMap()..remove('id');
    final count = await db.update(
      'refuelings',
      values,
      where: 'id = ?',
      whereArgs: [id],
    );
    return count == 1;
  }

  /// Zwraca false, jeżeli wpis już nie istnieje.
  Future<bool> delete(int id) async {
    _requireId(id);
    final db = await _database.database;
    return await db.delete('refuelings', where: 'id = ?', whereArgs: [id]) == 1;
  }

  int _requireId(int? id) {
    if (id == null || id <= 0) {
      throw ArgumentError.value(id, 'id', 'Wymagane jest dodatnie ID.');
    }
    return id;
  }
}
