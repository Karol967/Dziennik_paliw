import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fueltrack/data/app_database.dart';
import 'package:fueltrack/data/refueling_repository.dart';
import 'package:fueltrack/models/fuel_type.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../fixtures/refueling_records.dart';

void main() {
  late AppDatabase database;
  late RefuelingRepository repository;

  setUpAll(sqfliteFfiInit);
  setUp(() {
    database = AppDatabase(
      factory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    repository = RefuelingRepository(database);
  });
  tearDown(() => database.close());

  test('Nowa baza jest pusta', () async {
    expect(await repository.getAll(), isEmpty);
  });

  test(
    'Zapis i odczyt zachowują wszystkie pola bez zmiany obiektu wejściowego',
    () async {
      final draft = refuelingRecord(volumeMl: 42501, pricePerLiterGrosz: 649);
      final saved = await repository.create(draft);
      expect(saved.id, isPositive);
      expect(draft.id, isNull);
      expect(saved.toMap(), {...draft.toMap(), 'id': saved.id});
      expect((await repository.getById(saved.id!))!.toMap(), saved.toMap());
      expect((await repository.getAll()).single.toMap(), saved.toMap());
      final raw = (await (await database.database).query('refuelings')).single;
      expect(raw['volume_ml'], 42501);
      expect(raw['price_per_liter_grosz'], 649);
    },
  );

  test(
    'Odczyt, aktualizacja i usunięcie nieistniejącego wpisu są bezpieczne',
    () async {
      final existing = await repository.create(refuelingRecord());
      expect(await repository.getById(9999), isNull);
      expect(await repository.update(refuelingRecord(id: 9999)), isFalse);
      expect(await repository.delete(9999), isFalse);
      expect((await repository.getAll()).single.toMap(), existing.toMap());
    },
  );

  test('Aktualizacja zachowuje ID, zmienia wszystkie pola i pozwala wyczyścić opcjonalne', () async {
    final saved = await repository.create(refuelingRecord());
    final second = await repository.create(refuelingRecord());
    final changed = refuelingRecord(
      id: saved.id,
      refueledAtUtc: DateTime.utc(2025, 2, 1),
      utcOffsetMinutes: 60,
      odometerKm: 120000,
      volumeMl: 12345,
      pricePerLiterGrosz: 315,
      fuelType: FuelType.lpg,
      fullTank: false,
      stationName: null,
      note: null,
      locationAddress: null,
      latitude: null,
      longitude: null,
    );
    expect(await repository.update(changed), isTrue);
    expect((await repository.getById(saved.id!))!.toMap(), changed.toMap());
    expect((await repository.getById(second.id!))!.toMap(), second.toMap());
    expect(await repository.getAll(), hasLength(2));
  });

  test(
    'Usuwa wyłącznie wskazany wpis, ponowne usunięcie zwraca false',
    () async {
      final first = await repository.create(refuelingRecord());
      final second = await repository.create(refuelingRecord());
      expect(await repository.delete(first.id!), isTrue);
      expect(await repository.getById(first.id!), isNull);
      expect(await repository.delete(first.id!), isFalse);
      expect((await repository.getAll()).single.toMap(), second.toMap());
    },
  );

  test('Sortuje malejąco po momencie UTC, a przy remisie po ID', () async {
    final latest = await repository.create(refuelingRecord());
    final old = await repository.create(
      refuelingRecord(refueledAtUtc: DateTime.utc(2026, 9, 1)),
    );
    final tie = await repository.create(
      refuelingRecord(utcOffsetMinutes: -300),
    );
    expect((await repository.getAll()).map((record) => record.id), [
      tie.id,
      latest.id,
      old.id,
    ]);
    final changed = refuelingRecord(
      id: old.id,
      refueledAtUtc: DateTime.utc(2027),
    );
    await repository.update(changed);
    expect((await repository.getAll()).first.id, old.id);
  });

  test('Dopuszcza tę samą datę i przebieg dla kilku tankowań', () async {
    for (final fuel in FuelType.values) {
      await repository.create(refuelingRecord(fuelType: fuel));
    }
    expect(await repository.getAll(), hasLength(3));
  });

  test(
    'Zachowuje cytaty, polskie znaki i nowe linie bez interpretacji jako SQL',
    () async {
      const text = "Stacja O'Brien; '); DROP TABLE refuelings; --\nŁódź";
      final saved = await repository.create(
        refuelingRecord(stationName: text, note: text),
      );
      final restored = (await repository.getById(saved.id!))!;
      expect(restored.stationName, text);
      expect(restored.note, text);
      expect(await repository.getAll(), hasLength(1));
    },
  );

  test(
    'Odrzuca niepoprawne ID i próbę utworzenia wpisu z istniejącym ID',
    () async {
      for (final id in [0, -1]) {
        await expectLater(repository.getById(id), throwsArgumentError);
        await expectLater(repository.delete(id), throwsArgumentError);
      }
      await expectLater(
        repository.update(refuelingRecord()),
        throwsArgumentError,
      );
      await expectLater(
        repository.create(refuelingRecord(id: 1)),
        throwsArgumentError,
      );
      expect(await repository.getAll(), isEmpty);
    },
  );

  test('Plik zachowuje zapis, edycję i usunięcie po zamknięciu i ponownym otwarciu', () async {
    final directory = await Directory.systemTemp.createTemp(
      'fueltrack_repository_test_',
    );
    final databasePath = path.join(directory.path, AppDatabase.fileName);
    var diskDatabase = AppDatabase(
      factory: databaseFactoryFfi,
      databasePath: databasePath,
    );
    addTearDown(() async {
      await diskDatabase.close();
      await databaseFactoryFfi.deleteDatabase(databasePath);
      await directory.delete();
    });

    var diskRepository = RefuelingRepository(diskDatabase);
    final saved = await diskRepository.create(refuelingRecord());
    final removed = await diskRepository.create(
      refuelingRecord(latitude: null, longitude: null),
    );
    await diskDatabase.close();

    diskDatabase = AppDatabase(
      factory: databaseFactoryFfi,
      databasePath: databasePath,
    );
    diskRepository = RefuelingRepository(diskDatabase);
    expect((await diskRepository.getById(saved.id!))!.toMap(), saved.toMap());
    expect(
      (await diskRepository.getById(removed.id!))!.toMap(),
      removed.toMap(),
    );
    expect(await (await diskDatabase.database).getVersion(), 1);
    final changed = refuelingRecord(
      id: saved.id,
      note: 'Zmiana zapisana na dysku',
    );
    await diskRepository.update(changed);
    await diskRepository.delete(removed.id!);
    await diskDatabase.close();

    diskDatabase = AppDatabase(
      factory: databaseFactoryFfi,
      databasePath: databasePath,
    );
    diskRepository = RefuelingRepository(diskDatabase);
    expect((await diskRepository.getAll()).single.toMap(), changed.toMap());
    expect(await diskRepository.getById(removed.id!), isNull);
  });
}
