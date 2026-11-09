import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  AppDatabase({
    DatabaseFactory? factory,
    this.databasePath,
    this.name = fileName,
  }) : _factory = factory ?? databaseFactory;

  static const fileName = 'fueltrack.db';
  static const schemaVersion = 1;

  final DatabaseFactory _factory;
  final String name;
  final String? databasePath;
  Future<Database>? _opening;
  Future<void>? _closing;

  Future<Database> get database async {
    final closing = _closing;
    if (closing != null) await closing;
    final opening = _opening ??= _open();
    try {
      return await opening;
    } catch (_) {
      if (identical(_opening, opening)) _opening = null;
      rethrow;
    }
  }

  Future<Database> _open() async {
    final resolvedPath =
        databasePath ?? path.join(await _factory.getDatabasesPath(), name);
    return _factory.openDatabase(
      resolvedPath,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        onCreate: (db, version) => _migrate(db, 0, version),
        onUpgrade: _migrate,
        onDowngrade: (db, oldVersion, newVersion) async {
          throw StateError(
            'Baza ma nowszą wersję ($oldVersion) niż aplikacja ($newVersion).',
          );
        },
      ),
    );
  }

  // Sqflite wykonuje onCreate/onUpgrade w transakcji. Nową wersję dopisujemy
  // jako kolejny case; istniejących migracji nie zmieniamy.
  static Future<void> _migrate(Database db, int from, int to) async {
    for (var version = from + 1; version <= to; version++) {
      switch (version) {
        case 1:
          await db.execute(_createRefuelings);
          await db.execute('''
            CREATE INDEX idx_refuelings_date
            ON refuelings(refueled_at_utc_ms DESC, id DESC)
          ''');
          break;
        default:
          throw StateError('Brak migracji do wersji $version.');
      }
    }
  }

  Future<void> close() {
    final closing = _closing;
    if (closing != null) return closing;
    final opening = _opening;
    if (opening == null) return Future.value();
    final operation = () async {
      try {
        final db = await opening;
        await db.close();
      } finally {
        if (identical(_opening, opening)) _opening = null;
        _closing = null;
      }
    }();
    _closing = operation;
    return operation;
  }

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
