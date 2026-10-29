import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fueltrack/app.dart';
import 'package:fueltrack/data/app_database.dart';
import 'package:fueltrack/data/refueling_repository.dart';
import 'package:fueltrack/models/refueling.dart';
import 'package:fueltrack/ui/controllers/refueling_controller.dart';
import 'package:fueltrack/ui/view_data/refueling_view_mapper.dart';
import 'package:fueltrack/ui/widgets/refueling_history_card.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fixtures/refueling_records.dart';

class ControlledRepository extends RefuelingRepository {
  ControlledRepository(super.database);
  bool failReads = false;
  bool failWrites = false;
  int reads = 0;
  int writes = 0;
  int updates = 0;
  int deletes = 0;
  Completer<void>? writeGate;

  @override
  Future<List<Refueling>> getAll() async {
    reads++;
    if (failReads) throw StateError('Test błędu odczytu');
    return super.getAll();
  }

  @override
  Future<Refueling> create(Refueling entry) async {
    writes++;
    if (writeGate != null) await writeGate!.future;
    if (failWrites) throw StateError('Test błędu zapisu');
    return super.create(entry);
  }

  @override
  Future<bool> update(Refueling entry) async {
    updates++;
    if (writeGate != null) await writeGate!.future;
    if (failWrites) throw StateError('Test błędu aktualizacji');
    return super.update(entry);
  }

  @override
  Future<bool> delete(int id) async {
    deletes++;
    if (writeGate != null) await writeGate!.future;
    if (failWrites) throw StateError('Test błędu usunięcia');
    return super.delete(id);
  }
}

class TrackingController extends RefuelingController {
  TrackingController(super.repository);
  Future<void>? pendingSave;
  @override
  Future<void> add(Refueling entry) => pendingSave = super.add(entry);
  @override
  Future<void> update(Refueling entry) => pendingSave = super.update(entry);
  @override
  Future<void> delete(int id) => pendingSave = super.delete(id);
}

class Scenario {
  Scenario(this.database) : repository = ControlledRepository(database) {
    controller = TrackingController(repository);
  }
  final AppDatabase database;
  final ControlledRepository repository;
  late final TrackingController controller;
  bool disposed = false;

  Future<void> mount(WidgetTester tester) async {
    await tester.runAsync(controller.load);
    await tester.pumpWidget(FuelTrackApp(controller: controller));
    await tester.pumpAndSettle();
    addTearDown(() => dispose(tester));
  }

  Future<void> dispose(WidgetTester tester) async {
    if (disposed) return;
    disposed = true;
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
    await tester.runAsync(database.close);
  }
}

Finder field(String name) => find.descendant(
  of: find.byKey(ValueKey(name)),
  matching: find.byType(TextField),
);

Future<void> openForm(WidgetTester tester) async {
  final add = find.widgetWithText(FilledButton, 'Dodaj tankowanie');
  await tester.ensureVisible(add);
  await tester.tap(add);
  await tester.pumpAndSettle();
}

Future<void> fillForm(WidgetTester tester) async {
  for (final item in {
    'odometer': '125000',
    'liters': '42.501',
    'price-per-liter': '6,49',
  }.entries) {
    await tester.ensureVisible(field(item.key));
    await tester.enterText(field(item.key), item.value);
  }
  await tester.ensureVisible(find.byType(SwitchListTile));
  await tester.tap(find.byType(SwitchListTile));
  await tester.ensureVisible(field('station'));
  await tester.enterText(field('station'), 'Stacja testowa 3B');
  await tester.ensureVisible(field('note'));
  await tester.enterText(field('note'), 'Notatka zapisana w SQLite');
}

Future<void> save(WidgetTester tester, Scenario scenario) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  final button = find.widgetWithText(FilledButton, 'Zapisz tankowanie');
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    await tester.tap(button);
    try {
      await scenario.controller.pendingSave;
    } catch (_) {
      /* Błąd prezentuje formularz. */
    }
  });
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(sqfliteFfiInit);

  Scenario memoryScenario() => Scenario(
    AppDatabase(
      factory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    ),
  );

  testWidgets('Formularz → SQLite → pulpit → historia → szczegóły', (
    tester,
  ) async {
    final scenario = memoryScenario();
    await scenario.mount(tester);
    await openForm(tester);
    await fillForm(tester);
    await save(tester, scenario);
    expect(find.text('Dane tankowania'), findsNothing);
    expect(find.text('Stacja testowa 3B'), findsOneWidget);
    expect(find.text('Jeszcze bez tankowań'), findsNothing);
    expect(find.text('0,00 zł', findRichText: true), findsNothing);
    expect(scenario.repository.reads, 1);
    expect(scenario.repository.writes, 1);
    final stored = (await tester.runAsync(scenario.repository.getAll))!.single;
    expect(stored.volumeMl, 42501);
    expect(stored.pricePerLiterGrosz, 649);
    expect(stored.odometerKm, 125000);
    expect(stored.fullTank, isTrue);
    expect(stored.note, 'Notatka zapisana w SQLite');
    expect(stored.latitude, isNull);
    await tester.tap(find.text('Historia'));
    await tester.pumpAndSettle();
    expect(find.byType(RefuelingHistoryCard), findsOneWidget);
    await tester.tap(find.byType(RefuelingHistoryCard));
    await tester.pumpAndSettle();
    expect(find.text('Szczegóły tankowania'), findsOneWidget);
    expect(find.text('42,501 l'), findsOneWidget);
    expect(find.text('6,49 zł/l'), findsOneWidget);
    expect(find.text('275,83 zł'), findsOneWidget);
    for (final action in ['Edytuj', 'Usuń']) {
      expect(
        tester
            .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, action))
            .onPressed,
        isNotNull,
      );
    }
    await tester.tap(find.byTooltip('Wstecz'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Statystyki'));
    await tester.pumpAndSettle();
    expect(find.text('Twój dziennik jest jeszcze pusty.'), findsNothing);
    expect(find.text('0,00 zł'), findsNothing);
    expect(find.text('275,83 zł'), findsOneWidget);
  });

  testWidgets('Błędy wymaganych pól i precyzji są pod polami, bez zapisu', (
    tester,
  ) async {
    final scenario = memoryScenario();
    await scenario.mount(tester);
    await openForm(tester);
    await save(tester, scenario);
    expect(find.text('Wpisz przebieg.'), findsOneWidget);
    expect(find.text('Wpisz ilość paliwa.'), findsOneWidget);
    expect(find.text('Wpisz cenę za litr.'), findsOneWidget);
    for (final item in {
      'odometer': '-1',
      'liters': '1,0001',
      'price-per-liter': '1,001',
    }.entries) {
      await tester.ensureVisible(field(item.key));
      await tester.enterText(field(item.key), item.value);
    }
    await save(tester, scenario);
    expect(find.text('Wpisz nieujemną liczbę całkowitą.'), findsOneWidget);
    expect(
      find.text('Dozwolone są maksymalnie 3 miejsca po przecinku.'),
      findsOneWidget,
    );
    expect(
      find.text('Dozwolone są maksymalnie 2 miejsca po przecinku.'),
      findsOneWidget,
    );
    expect(scenario.repository.writes, 0);
  });

  testWidgets('Błąd zapisu zachowuje pola i pozwala ponowić zapis', (
    tester,
  ) async {
    final scenario = memoryScenario();
    scenario.repository.failWrites = true;
    await scenario.mount(tester);
    await openForm(tester);
    await fillForm(tester);
    await save(tester, scenario);
    expect(
      find.textContaining('Nie udało się zapisać tankowania.'),
      findsOneWidget,
    );
    expect(
      tester.widget<TextField>(field('liters')).controller!.text,
      '42,501',
    );
    expect(
      tester.widget<TextField>(field('note')).controller!.text,
      'Notatka zapisana w SQLite',
    );
    expect(scenario.controller.entries, isEmpty);
    scenario.repository.failWrites = false;
    await save(tester, scenario);
    expect(find.text('Dane tankowania'), findsNothing);
    expect(scenario.controller.entries, hasLength(1));
  });

  testWidgets(
    'Opóźniony zapis blokuje ponowne kliknięcie i tworzy jeden wpis',
    (tester) async {
      final scenario = memoryScenario();
      scenario.repository.writeGate = Completer<void>();
      await scenario.mount(tester);
      await openForm(tester);
      await fillForm(tester);
      final button = find.widgetWithText(FilledButton, 'Zapisz tankowanie');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pump();
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Zapisywanie…'),
            )
            .onPressed,
        isNull,
      );
      await tester.tapAt(tester.getCenter(find.text('Zapisywanie…')));
      expect(scenario.repository.writes, 1);
      await tester.runAsync(() async {
        scenario.repository.writeGate!.complete();
        await scenario.controller.pendingSave;
      });
      await tester.pumpAndSettle();
      expect(scenario.controller.entries, hasLength(1));
    },
  );

  testWidgets('Błąd odczytu ma ponowienie i nie udaje pustej bazy', (
    tester,
  ) async {
    final scenario = memoryScenario();
    scenario.repository.failReads = true;
    await scenario.mount(tester);
    expect(
      find.textContaining('Nie udało się odczytać tankowań.'),
      findsOneWidget,
    );
    expect(find.text('Jeszcze bez tankowań'), findsNothing);
    scenario.repository.failReads = false;
    await tester.runAsync(() async {
      await tester.tap(find.text('Spróbuj ponownie'));
      await scenario.controller.load();
    });
    await tester.pumpAndSettle();
    expect(find.text('Jeszcze bez tankowań'), findsOneWidget);
    expect(scenario.repository.reads, 2);
  });

  testWidgets(
    'Ponowne uruchomienie interfejsu z nową instancją bazy zachowuje wpis',
    (tester) async {
      final directory = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('fueltrack_flow_test_'),
      ))!;
      final file = path.join(directory.path, AppDatabase.fileName);
      addTearDown(() async {
        await tester.runAsync(() async {
          await databaseFactoryFfi.deleteDatabase(file);
          await directory.delete();
        });
      });
      final first = Scenario(
        AppDatabase(factory: databaseFactoryFfi, databasePath: file),
      );
      await first.mount(tester);
      await openForm(tester);
      await fillForm(tester);
      await save(tester, first);
      await first.dispose(tester);
      final second = Scenario(
        AppDatabase(factory: databaseFactoryFfi, databasePath: file),
      );
      await second.mount(tester);
      expect(find.text('Stacja testowa 3B'), findsOneWidget);
      expect(second.controller.entries.single.volumeMl, 42501);
      await tester.tap(find.text('Historia'));
      await tester.pumpAndSettle();
      expect(find.byType(RefuelingHistoryCard), findsOneWidget);
    },
  );

  test(
    'Mapper zachowuje strefę wpisu i formatuje dane oraz obliczony koszt',
    () {
      final model = refuelingRecord(
        id: 7,
        refueledAtUtc: DateTime.utc(2025, 1, 31, 23, 30),
      );
      final view = RefuelingViewMapper.fromModel(model);
      expect(view.dateTime, DateTime.utc(2025, 2, 1, 1, 30));
      expect(view.sortTime, DateTime.utc(2025, 1, 31, 23, 30));
      expect(view.cost, '275,83');
      expect(view.liters, '42,500');
      expect(view.pricePerLiter, '6,49');
      expect(view.odometer, '125 000');
      expect(view.latitude, '52,2297');
    },
  );
}
