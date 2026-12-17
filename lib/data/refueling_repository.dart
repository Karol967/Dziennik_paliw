// tutaj aplikacja zapisuje i odczytuje tankowania z lokalnej bazy

import '../models/refueling.dart';
import 'app_database.dart';

// ta klasa przekłada wpisy aplikacji na wiersze w tabeli sqlite
class RefuelingRepository {
  RefuelingRepository(this._database);

  // repozytorium pracuje na przekazanej bazie
  final AppDatabase _database;

  // dodaje tankowanie do bazy i zwraca wpis z nadanym id
  Future<Refueling> create(Refueling refueling) async {
    // przy dodawaniu numer wpisu nadaje sama baza
    if (refueling.id != null) {
      throw ArgumentError.value(
        refueling.id,
        'id',
        'Nowy wpis nie może mieć ID.',
      );
    }
    // otwieramy bazę jeśli jeszcze nie jest gotowa
    final db = await _database.database;
    // zamieniamy wpis na pola tabeli i odbieramy jego id, komunikajca z bazą SQLite
    final id = await db.insert('refuelings', refueling.toMap());
    // oddajemy kopię z id żeby ekran mógł później edytować ten wpis
    return refueling.withId(id);
  }

  // pobiera wszystkie tankowania od najnowszego do najstarszego
  Future<List<Refueling>> getAll() async {
    final db = await _database.database;
    final rows = await db.query(
      'refuelings',
      // nowsze wpisy idą na początek a przy tym samym czasie decyduje id
      orderBy: 'refueled_at_utc_ms DESC, id DESC',
    );
    // z każdego wiersza tworzymy obiekt tankowania
    return rows.map(Refueling.fromMap).toList();
  }

  /// szuka wpisu po id i zwraca null gdy go nie ma
  Future<Refueling?> getById(int id) async {
    // najpierw sprawdzamy czy numer wpisu jest poprawny
    _requireId(id);
    final db = await _database.database;
    final rows = await db.query(
      'refuelings',
      // znak zapytania bierze wartość z listy poniżej
      where: 'id = ?',
      whereArgs: [id],
      // wystarczy jeden wynik ponieważ id identyfikuje jeden wpis
      limit: 1,
    );
    // przy braku wyniku zwracamy null
    return rows.isEmpty ? null : Refueling.fromMap(rows.single);
  }

  /// zmienia istniejący wpis i zwraca false gdy go już nie ma
  Future<bool> update(Refueling refueling) async {
    final id = _requireId(refueling.id);
    final db = await _database.database;
    // zmieniamy dane tankowania a numer wpisu zostaje ten sam
    final values = refueling.toMap()..remove('id');
    // zapis trafia tylko do wiersza o podanym id
    final count = await db.update(
      'refuelings',
      values,
      where: 'id = ?',
      whereArgs: [id],
    );
    // liczba zmienionych wierszy mówi czy wpis jeszcze istniał
    return count == 1;
  }

  /// usuwa wpis po id i zwraca false gdy go już nie ma
  Future<bool> delete(int id) async {
    _requireId(id);
    final db = await _database.database;
    // usunięcie się udało jeśli baza usunęła jeden wiersz
    return await db.delete('refuelings', where: 'id = ?', whereArgs: [id]) == 1;
  }

  // sprawdza czy id jest dodatnie
  int _requireId(int? id) {
    // brak numeru albo niedodatni numer odrzucamy przed zapytaniem
    if (id == null || id <= 0) {
      throw ArgumentError.value(id, 'id', 'Wymagane jest dodatnie ID.');
    }
    return id;
  }
}
