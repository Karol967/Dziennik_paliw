import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fueltrack/data/app_database.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../fixtures/refueling_records.dart';

void main() {
  late AppDatabase database;

  setUpAll(sqfliteFfiInit);
  setUp(() {
    database = AppDatabase(
      factory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
  });
  tearDown(() => database.close());

  Future<void> reject(Map<String, Object?> changes) async {
    final db = await database.database;
    await expectLater(
      db.insert('refuelings', {...refuelingRecord().toMap(), ...changes}),
      throwsA(isA<DatabaseException>()),
      reason: changes.toString(),
    );
    expect(await db.query('refuelings'), isEmpty);
  }

  test('Tworzy wersję 1, pełny schemat i indeks daty', () async {
    final db = await database.database;
    expect(await db.getVersion(), AppDatabase.schemaVersion);
    final columns = await db.rawQuery('PRAGMA table_info(refuelings)');
    expect(columns.map((row) => row['name']), [
      'id',
      'refueled_at_utc_ms',
      'utc_offset_minutes',
      'odometer_km',
      'volume_ml',
      'price_per_liter_grosz',
      'fuel_type',
      'full_tank',
      'station_name',
      'note',
      'location_address',
      'latitude',
      'longitude',
    ]);
    final index = await db.rawQuery('PRAGMA index_info(idx_refuelings_date)');
    expect(index.map((row) => row['name']), ['refueled_at_utc_ms', 'id']);
  });

  test('NOT NULL chroni wszystkie obowiązkowe pola', () async {
    for (final column in [
      'refueled_at_utc_ms',
      'utc_offset_minutes',
      'odometer_km',
      'volume_ml',
      'price_per_liter_grosz',
      'fuel_type',
      'full_tank',
    ]) {
      await reject({column: null});
    }
  });

  test(
    'SQL odrzuca niedodatnie ID, litry i cenę oraz ujemny przebieg',
    () async {
      for (final changes in <Map<String, Object?>>[
        {'id': 0},
        {'id': -1},
        {'odometer_km': -1},
        {'volume_ml': 0},
        {'volume_ml': -1},
        {'price_per_liter_grosz': 0},
        {'price_per_liter_grosz': -1},
      ]) {
        await reject(changes);
      }
    },
  );

  test(
    'SQL odrzuca ułamki i tekst w polach jednostek całkowitych i czasu',
    () async {
      for (final column in [
        'refueled_at_utc_ms',
        'utc_offset_minutes',
        'odometer_km',
        'volume_ml',
        'price_per_liter_grosz',
        'full_tank',
      ]) {
        await reject({column: 1.5});
        await reject({column: 'abc'});
      }
    },
  );

  test(
    'SQL odrzuca niepoprawne paliwa, flagi, przesunięcia i znaczniki czasu',
    () async {
      for (final changes in <Map<String, Object?>>[
        {'fuel_type': 'gasoline'},
        {'fuel_type': 'Diesel'},
        {'fuel_type': ''},
        {'full_tank': 2},
        {'full_tank': -1},
        {'utc_offset_minutes': -841},
        {'utc_offset_minutes': 841},
        {'refueled_at_utc_ms': -8640000000000001},
        {'refueled_at_utc_ms': 8640000000000001},
      ]) {
        await reject(changes);
      }
    },
  );

  test('SQL odrzuca niepełną parę i współrzędne poza zakresem', () async {
    for (final changes in <Map<String, Object?>>[
      {'latitude': null},
      {'longitude': null},
      {'latitude': -90.001},
      {'latitude': 90.001},
      {'longitude': -180.001},
      {'longitude': 180.001},
      {'latitude': 'nieznana'},
      {'longitude': 'nieznana'},
      {'latitude': double.infinity},
      {'longitude': double.negativeInfinity},
    ]) {
      await reject(changes);
    }
  });

  test(
    'SQL przyjmuje graniczne współrzędne, zero przebiegu i minimalne jednostki',
    () async {
      final db = await database.database;
      for (final coordinates in [(-90.0, -180.0), (90.0, 180.0), (0.0, 0.0)]) {
        await db.insert('refuelings', {
          ...refuelingRecord().toMap(),
          'odometer_km': 0,
          'volume_ml': 1,
          'price_per_liter_grosz': 1,
          'latitude': coordinates.$1,
          'longitude': coordinates.$2,
        });
      }
      final rows = await db.rawQuery('''
      SELECT typeof(volume_ml) AS volume_type,
             typeof(price_per_liter_grosz) AS price_type
      FROM refuelings
    ''');
      expect(rows, hasLength(3));
      for (final row in rows) {
        expect(row, {'volume_type': 'integer', 'price_type': 'integer'});
      }
    },
  );

  test('Adres jest niezależny od współrzędnych, a wszystkie opcjonalne pola mogą być NULL', () async {
    final db = await database.database;
    await db.insert(
      'refuelings',
      refuelingRecord(
        stationName: null,
        note: null,
        locationAddress: null,
        latitude: null,
        longitude: null,
      ).toMap(),
    );
    await db.insert(
      'refuelings',
      refuelingRecord(latitude: null, longitude: null).toMap(),
    );
    final rows = await db.query('refuelings', orderBy: 'id ASC');
    expect(rows.first['location_address'], isNull);
    expect(rows.last['location_address'], 'Warszawa, ulica Testowa 1');
    expect(rows.last['latitude'], isNull);
  });

  test('Niepoprawna aktualizacja SQL nie zmienia istniejącego wpisu', () async {
    final db = await database.database;
    final id = await db.insert('refuelings', refuelingRecord().toMap());
    final before = (await db.query('refuelings')).single;
    await expectLater(
      db.update(
        'refuelings',
        {'volume_ml': 0, 'note': 'Ta zmiana nie może zostać zapisana'},
        where: 'id = ?',
        whereArgs: [id],
      ),
      throwsA(isA<DatabaseException>()),
    );
    expect((await db.query('refuelings')).single, before);
  });

  test(
    'Równoległe otwarcia współdzielą połączenie, a close jest powtarzalne',
    () async {
      final handles = await Future.wait(
        List.generate(5, (_) => database.database),
      );
      for (final handle in handles) {
        expect(identical(handle, handles.first), isTrue);
      }
      await Future.wait([database.close(), database.close()]);
      expect(handles.first.isOpen, isFalse);
      final reopened = await database.database;
      expect(identical(reopened, handles.first), isFalse);
      expect(reopened.isOpen, isTrue);
      expect(await reopened.getVersion(), 1);
    },
  );

  test(
    'Odczyt podczas zamykania czeka na zamknięcie i otwiera nowe połączenie',
    () async {
      final opening = database.database;
      final closing = database.close();
      final nextOpening = database.database;
      final oldHandle = await opening;
      await closing;
      final newHandle = await nextOpening;
      expect(oldHandle.isOpen, isFalse);
      expect(newHandle.isOpen, isTrue);
      expect(identical(oldHandle, newHandle), isFalse);
    },
  );

  test('Close przed pierwszym otwarciem nie tworzy bazy i pozwala ją później otworzyć', () async {
    await database.close();
    await database.close();
    expect(await (await database.database).getVersion(), 1);
  });

  test('Nowsza wersja bazy nie jest usuwana, a błąd otwarcia nie blokuje ponowienia', () async {
    final directory = await Directory.systemTemp.createTemp(
      'fueltrack_version_test_',
    );
    final databasePath = path.join(directory.path, AppDatabase.fileName);
    final diskDatabase = AppDatabase(
      factory: databaseFactoryFfi,
      databasePath: databasePath,
    );
    addTearDown(() async {
      await diskDatabase.close();
      await databaseFactoryFfi.deleteDatabase(databasePath);
      await directory.delete();
    });
    final newer = await databaseFactoryFfi.openDatabase(
      databasePath,
      options: OpenDatabaseOptions(
        version: 2,
        onCreate: (db, version) async {
          await db.execute('CREATE TABLE future_data (value TEXT NOT NULL)');
          await db.insert('future_data', {'value': 'Zachowaj te dane'});
        },
      ),
    );
    await newer.close();
    await expectLater(diskDatabase.database, throwsStateError);

    final check = await databaseFactoryFfi.openDatabase(databasePath);
    expect(await check.getVersion(), 2);
    expect(
      (await check.query('future_data')).single['value'],
      'Zachowaj te dane',
    );
    await check.close();

    // Wyłącznie plik utworzony przez ten test: symulacja naprawy otoczenia.
    await databaseFactoryFfi.deleteDatabase(databasePath);
    expect(await (await diskDatabase.database).getVersion(), 1);
  });
}
