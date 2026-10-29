import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fueltrack/data/app_database.dart';
import 'package:fueltrack/data/refueling_repository.dart';
import 'package:fueltrack/logic/refueling_input.dart';
import 'package:fueltrack/logic/refueling_validation.dart';
import 'package:fueltrack/models/refueling.dart';
import 'package:fueltrack/ui/controllers/refueling_controller.dart';
import 'package:fueltrack/ui/forms/refueling_form_values.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../fixtures/refueling_records.dart';

Refueling at(int day, int odometer, {int? id}) => refuelingRecord(
  id: id,
  refueledAtUtc: DateTime.utc(2025, 1, day),
  odometerKm: odometer,
);

void main() {
  setUpAll(sqfliteFfiInit);
  late AppDatabase database;
  late RefuelingRepository repository;
  late RefuelingController controller;
  setUp(() {
    database = AppDatabase(
      factory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    repository = RefuelingRepository(database);
    controller = RefuelingController(repository);
  });
  tearDown(() async {
    controller.dispose();
    await database.close();
  });

  test(
    'Historyczny wpis pasuje pomiędzy daty niezależnie od kolejności dodania',
    () async {
      await controller.add(at(30, 3000));
      await controller.add(at(1, 1000));
      await controller.add(at(15, 2000));
      expect(controller.entries.map((e) => e.odometerKm), [3000, 2000, 1000]);
      expect(await repository.getAll(), hasLength(3));
    },
  );

  test(
    'Chronologia odrzuca zbyt mały i zbyt duży przebieg, także po zmianie daty',
    () async {
      await controller.add(at(1, 1000));
      await controller.add(at(30, 3000));
      for (final odo in [999, 3001]) {
        await expectLater(
          controller.add(at(15, odo)),
          throwsA(isA<RefuelingValidationException>()),
        );
      }
      await controller.add(at(15, 2000));
      final id = controller.entries[1].id!;
      await expectLater(
        controller.update(at(31, 2000, id: id)),
        throwsA(isA<RefuelingValidationException>()),
      );
      await expectLater(
        controller.update(at(15, 999, id: id)),
        throwsA(isA<RefuelingValidationException>()),
      );
      await expectLater(
        controller.update(at(15, 3001, id: id)),
        throwsA(isA<RefuelingValidationException>()),
      );
      expect((await repository.getById(id))!.odometerKm, 2000);
    },
  );

  test(
    'Równe przebiegi są dozwolone; ten sam moment nie ustala kolejności',
    () async {
      await controller.add(at(1, 1000));
      await controller.add(at(3, 1000));
      await controller.add(at(2, 1000));
      await controller.add(at(3, 1001));
      expect(controller.entries, hasLength(4));
    },
  );

  test(
    'Aktualizacja wyklucza własne ID, nie duplikuje i aktualizuje kolejność',
    () async {
      await controller.add(at(10, 1000));
      await controller.add(at(20, 2000));
      final id = controller.entries.last.id!;
      await controller.update(at(21, 2500, id: id));
      expect(controller.entries.first.id, id);
      expect(controller.entries, hasLength(2));
      expect(
        (await repository.getAll()).map((e) => e.id).toSet(),
        hasLength(2),
      );
      expect((await repository.getById(id))!.odometerKm, 2500);
    },
  );

  test(
    'Brak rekordu przy edycji i usuwaniu usuwa nieaktualny wpis z pamięci',
    () async {
      await controller.add(at(1, 1000));
      final entry = controller.entries.single;
      await repository.delete(entry.id!);
      await expectLater(
        controller.update(entry),
        throwsA(isA<MissingRefuelingException>()),
      );
      expect(controller.entries, isEmpty);
      await expectLater(
        controller.delete(entry.id!),
        throwsA(isA<MissingRefuelingException>()),
      );
      expect(await repository.getAll(), isEmpty);
    },
  );

  test('Edycja zachowuje ID, moment, strefę i pełną lokalizację', () async {
    final original = await repository.create(
      refuelingRecord(
        refueledAtUtc: DateTime.utc(2025),
        utcOffsetMinutes: -330,
      ),
    );
    final values = RefuelingFormValues.fromModel(original);
    final parsed = RefuelingInput.parse(
      original: original,
      dateTime: values.dateTime,
      odometer: values.odometer,
      liters: values.liters,
      price: values.pricePerLiter,
      fuel: original.fuelType,
      fullTank: false,
      station: 'Nowa stacja',
      note: 'Nowa notatka',
    );
    await controller.load();
    await controller.update(parsed);
    final stored = (await repository.getById(original.id!))!;
    expect(stored.id, original.id);
    expect(stored.refueledAtUtc, original.refueledAtUtc);
    expect(stored.utcOffsetMinutes, -330);
    expect(stored.latitude, original.latitude);
    expect(stored.longitude, original.longitude);
    expect(stored.locationAddress, original.locationAddress);
    expect(stored.stationName, 'Nowa stacja');
  });

  test('UTC wyznacza chronologię mimo różnych stref prezentacji', () {
    final first = refuelingRecord(
      refueledAtUtc: DateTime.utc(2025, 1, 1, 10),
      utcOffsetMinutes: 840,
      odometerKm: 2000,
    );
    final next = refuelingRecord(
      refueledAtUtc: DateTime.utc(2025, 1, 1, 11),
      utcOffsetMinutes: -720,
      odometerKm: 1000,
    );
    expect(
      () => RefuelingValidation.chronology(next, [first]),
      throwsA(isA<RefuelingValidationException>()),
    );
  });

  test(
    'Plik testowy zachowuje edycję i usunięcie po nowych instancjach bazy',
    () async {
      final directory = await Directory.systemTemp.createTemp('fueltrack_3c_');
      final filename = '${directory.path}/test.db';
      Future<AppDatabase> open() async =>
          AppDatabase(factory: databaseFactoryFfi, databasePath: filename);
      AppDatabase? fileDatabase;
      RefuelingController? fileController;
      try {
        fileDatabase = await open();
        fileController = RefuelingController(RefuelingRepository(fileDatabase));
        await fileController.add(at(1, 1000));
        final deletedId = fileController.entries.single.id!;
        await fileController.add(at(2, 2000));
        final editedId = fileController.entries.first.id!;
        await fileController.update(at(2, 2100, id: editedId));
        await fileController.delete(deletedId);
        fileController.dispose();
        fileController = null;
        await fileDatabase.close();
        fileDatabase = await open();
        fileController = RefuelingController(RefuelingRepository(fileDatabase));
        await fileController.load();
        expect(fileController.entries.single.id, editedId);
        expect(fileController.entries.single.odometerKm, 2100);
      } finally {
        fileController?.dispose();
        await fileDatabase?.close();
        await directory.delete(recursive: true);
      }
    },
  );
}
