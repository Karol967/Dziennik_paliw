// tutaj otwieramy lokalną bazę i tworzymy tabelę na tankowania

import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

// ta klasa zarządza plikiem sqlite i dba o wersję tabeli
class AppDatabase {
  // na potrzeby testów można podać własną ścieżkę i sposób otwierania bazy
  AppDatabase({
    DatabaseFactory? factory,
    this.databasePath,
    this.name = fileName,
  }) : _factory = factory ?? databaseFactory;

  // to domyślna nazwa gdy nie podamy nazwy bazy konta
  static const fileName = 'fueltrack.db';
  // ten numer oznacza wersję układu tabeli
  static const schemaVersion = 1;

  final DatabaseFactory _factory;
  final String name;
  final String? databasePath;
  // zapamiętujemy otwieranie żeby kolejne odczyty mogły czekać na ten sam wynik
  Future<Database>? _opening;
  // tu trzymamy trwające zamykanie pliku
  Future<void>? _closing;

  // zwraca otwartą bazę albo otwiera ją przy pierwszym użyciu
  Future<Database> get database async {
    final closing = _closing;
    // czekamy jeśli ktoś jeszcze zamyka plik
    if (closing != null) await closing;
    // otwieramy tylko wtedy gdy nie ma wcześniejszego otwarcia
    final opening = _opening ??= _open();
    try {
      return await opening;
    } catch (_) {
      // po błędzie czyścimy tę próbę żeby dało się otworzyć bazę ponownie
      if (identical(_opening, opening)) _opening = null;
      // przekazujemy błąd dalej do kodu który używa bazy
      rethrow;
    }
  }

  // wybiera plik bazy i ustawia co zrobić przy pierwszym otwarciu lub zmianie wersji
  Future<Database> _open() async {
    // używamy podanej ścieżki albo folderu baz danych telefonu
    final resolvedPath =
        databasePath ?? path.join(await _factory.getDatabasesPath(), name);
    return _factory.openDatabase(
      resolvedPath,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        // nowy plik zaczyna od zera i dostaje całą strukturę
        onCreate: (db, version) => _migrate(db, 0, version),
        // istniejący plik przechodzi tylko przez brakujące wersje
        onUpgrade: _migrate,
        // przerywamy otwarcie jeśli plik pochodzi z nowszej wersji aplikacji
        onDowngrade: (db, oldVersion, newVersion) async {
          throw StateError(
            'Baza ma nowszą wersję ($oldVersion) niż aplikacja ($newVersion).',
          );
        },
      ),
    );
  }

  // baza wykonuje całą zmianę wersji za jednym razem
  // przy następnej wersji dopisujemy kolejny krok
  // wprowadza po kolei zmiany potrzebne do nowej wersji bazy
  static Future<void> _migrate(Database db, int from, int to) async {
    // przechodzimy po każdej brakującej wersji po kolei
    for (var version = from + 1; version <= to; version++) {
      switch (version) {
        case 1:
          // pierwsza wersja tworzy tabelę tankowań
          await db.execute(_createRefuelings);
          // indeks ułatwia pobieranie wpisów od najnowszego
          await db.execute('''
            CREATE INDEX idx_refuelings_date
            ON refuelings(refueled_at_utc_ms DESC, id DESC)
          ''');
          break;
        // brak kroku dla danej wersji oznacza błąd
        default:
          throw StateError('Brak migracji do wersji $version.');
      }
    }
  }

  // zamyka bazę po zakończeniu otwierania
  Future<void> close() {
    final closing = _closing;
    // kolejne wywołanie korzysta z zamykania które już trwa
    if (closing != null) return closing;
    final opening = _opening;
    // jeśli bazy jeszcze nie otwarto nie ma czego zamykać
    if (opening == null) return Future.value();
    final operation = () async {
      try {
        // czekamy aż otwieranie zakończy się przed zamknięciem
        final db = await opening;
        await db.close();
      } finally {
        // po zamknięciu kolejny odczyt będzie mógł otworzyć plik od nowa
        if (identical(_opening, opening)) _opening = null;
        // czyścimy stan zamykania nawet gdy się nie udało
        _closing = null;
      }
    }();
    // zapamiętujemy zamykanie żeby odczyt mógł na nie poczekać
    _closing = operation;
    return operation;
  }

  // baza sama pilnuje poprawnych zakresów i tego żeby współrzędne były w parze
  // czas tankowania zapisujemy w milisekundach utc a ilość paliwa w mililitrach
  // cena za litr jest zapisana w groszach a stacja i notatka są opcjonalne
  static const _createRefuelings = '''
    CREATE TABLE refuelings (
      id INTEGER PRIMARY KEY CHECK(id > 0),
      refueled_at_utc_ms INTEGER NOT NULL CHECK(
        typeof(refueled_at_utc_ms) = 'integer'
        AND refueled_at_utc_ms BETWEEN -8640000000000000 AND 8640000000000000
      ),
      utc_offset_minutes INTEGER NOT NULL CHECK(
        typeof(utc_offset_minutes) = 'integer'
        AND utc_offset_minutes BETWEEN -840 AND 840
      ),
      odometer_km INTEGER NOT NULL CHECK(
        typeof(odometer_km) = 'integer' AND odometer_km >= 0
      ),
      volume_ml INTEGER NOT NULL CHECK(
        typeof(volume_ml) = 'integer' AND volume_ml > 0
      ),
      price_per_liter_grosz INTEGER NOT NULL CHECK(
        typeof(price_per_liter_grosz) = 'integer' AND price_per_liter_grosz > 0
      ),
      fuel_type TEXT NOT NULL CHECK(fuel_type IN ('petrol', 'diesel', 'lpg')),
      full_tank INTEGER NOT NULL CHECK(
        typeof(full_tank) = 'integer' AND full_tank IN (0, 1)
      ),
      station_name TEXT,
      note TEXT,
      location_address TEXT,
      latitude REAL CHECK(
        latitude IS NULL OR (
          typeof(latitude) IN ('real', 'integer') AND latitude BETWEEN -90 AND 90
        )
      ),
      longitude REAL CHECK(
        longitude IS NULL OR (
          typeof(longitude) IN ('real', 'integer') AND longitude BETWEEN -180 AND 180
        )
      ),
      CHECK(
        (latitude IS NULL AND longitude IS NULL)
        OR (latitude IS NOT NULL AND longitude IS NOT NULL)
      )
    )
  ''';
}
