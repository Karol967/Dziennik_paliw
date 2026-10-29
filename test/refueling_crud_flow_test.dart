import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fueltrack/data/app_database.dart';
import 'package:fueltrack/ui/widgets/refueling_history_card.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fixtures/refueling_records.dart';
import 'refueling_flow_test.dart' as flow;

Future<void> tapAction(WidgetTester tester, String label) async {
  final button = find.widgetWithText(OutlinedButton, label);
  await tester.ensureVisible(button);
  await tester.runAsync(() => tester.tap(button));
  await tester.pumpAndSettle();
}

Future<void> openDetails(WidgetTester tester) async {
  await tester.tap(find.text('Historia'));
  await tester.pumpAndSettle();
  if (find.byType(RefuelingHistoryCard).evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      find.byType(RefuelingHistoryCard),
      150,
      scrollable: find.descendant(
        of: find.byKey(const PageStorageKey('history')),
        matching: find.byType(Scrollable),
      ),
    );
  }
  final label = find
      .descendant(
        of: find.byType(RefuelingHistoryCard).first,
        matching: find.byType(Text),
      )
      .first;
  await tester.ensureVisible(label);
  await tester.pumpAndSettle();
  await tester.tap(label);
  await tester.pumpAndSettle();
}

Future<void> editField(WidgetTester tester, String name, String value) async {
  await tester.ensureVisible(flow.field(name));
  await tester.enterText(flow.field(name), value);
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
}

Future<void> saveEdit(WidgetTester tester, flow.Scenario scenario) async {
  final save = find.widgetWithText(FilledButton, 'Zapisz zmiany');
  await tester.ensureVisible(save);
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    await tester.tap(save);
    try {
      await scenario.controller.pendingSave;
    } catch (_) {
      /* Komunikat w UI. */
    }
  });
  await tester.pumpAndSettle();
}

Future<void> confirmDelete(WidgetTester tester, flow.Scenario scenario) async {
  await tapAction(tester, 'Usuń');
  await tester.runAsync(() async {
    await tester.tap(find.widgetWithText(FilledButton, 'Usuń'));
    await tester.pump(); // Wznów await showDialog przed oczekiwaniem na SQLite.
    try {
      await scenario.controller.pendingSave;
    } catch (_) {
      /* Komunikat w UI. */
    }
  });
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(sqfliteFfiInit);
  flow.Scenario memory() => flow.Scenario(
    AppDatabase(
      factory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    ),
  );

  Future<int> seed(
    WidgetTester tester,
    flow.Scenario scenario, {
    int day = 10,
    int odo = 1000,
    String station = 'Stacja 3C',
  }) async {
    final saved = await tester.runAsync(
      () => scenario.repository.create(
        refuelingRecord(
          refueledAtUtc: DateTime.utc(2025, 1, day, 12, 34, 56),
          odometerKm: odo,
          stationName: station,
        ),
      ),
    );
    return saved!.id!;
  }

  testWidgets(
    'Edycja wypełnia pola, zachowuje ID/GPS i odświeża szczegóły, historię, pulpit',
    (tester) async {
      final scenario = memory();
      final id = await seed(tester, scenario);
      await scenario.mount(tester);
      await openDetails(tester);
      await tapAction(tester, 'Edytuj');
      expect(find.text('Edytuj tankowanie'), findsOneWidget);
      expect(find.text('Zapisana lokalizacja'), findsOneWidget);
      for (final value in {
        'odometer': '1000',
        'liters': '42,500',
        'price-per-liter': '6,49',
        'station': 'Stacja 3C',
        'note': 'Pierwsza linia\nDruga linia',
      }.entries) {
        expect(
          tester.widget<TextField>(flow.field(value.key)).controller!.text,
          value.value,
        );
      }
      await editField(tester, 'odometer', '1010');
      await editField(tester, 'liters', '43.125');
      await editField(tester, 'station', 'Zmieniona stacja');
      await editField(tester, 'note', 'Notatka po edycji');
      await saveEdit(tester, scenario);
      expect(find.text('Szczegóły tankowania'), findsOneWidget);
      expect(find.text('Zmieniona stacja'), findsNWidgets(2));
      expect(find.text('43,125 l'), findsOneWidget);
      expect(find.text('Notatka po edycji'), findsOneWidget);
      final stored = (await tester.runAsync(scenario.repository.getAll))!
          .single;
      expect(stored.id, id);
      expect(stored.latitude, 52.2297);
      expect(stored.longitude, 21.0122);
      expect(stored.locationAddress, 'Warszawa, ulica Testowa 1');
      expect(stored.refueledAtUtc, DateTime.utc(2025, 1, 10, 12, 34, 56));
      expect(scenario.repository.updates, 1);
      expect(scenario.repository.reads, 2); // Start + jawne sprawdzenie testu.
      await tester.tap(find.byTooltip('Wstecz'));
      await tester.pumpAndSettle();
      expect(find.text('Zmieniona stacja'), findsOneWidget);
      await tester.tap(find.text('Pulpit'));
      await tester.pumpAndSettle();
      expect(find.text('Zmieniona stacja'), findsOneWidget);
    },
  );

  testWidgets(
    'Anulowanie usunięcia nic nie zmienia; usunięcie ostatniego wpisu przywraca puste ekrany',
    (tester) async {
      final scenario = memory();
      await seed(tester, scenario);
      await scenario.mount(tester);
      await openDetails(tester);
      await tapAction(tester, 'Usuń');
      expect(
        find.textContaining('Stacja 3C · 42,500 l · 1 000 km'),
        findsOneWidget,
      );
      await tester.runAsync(() => tester.tap(find.text('Anuluj')));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      expect(scenario.repository.deletes, 0);
      expect(scenario.controller.entries, hasLength(1));
      await confirmDelete(tester, scenario);
      expect(find.text('Szczegóły tankowania'), findsNothing);
      expect(find.text('Jeszcze bez wpisów'), findsOneWidget);
      expect(scenario.repository.deletes, 1);
      expect((await tester.runAsync(scenario.repository.getAll)), isEmpty);
      await tester.tap(find.text('Pulpit'));
      await tester.pumpAndSettle();
      expect(find.text('Jeszcze bez tankowań'), findsOneWidget);
    },
  );

  testWidgets('Po usunięciu najnowszego wpisu pulpit pokazuje poprzedni', (
    tester,
  ) async {
    final scenario = memory();
    await seed(tester, scenario, day: 1, station: 'Poprzednia stacja');
    await seed(tester, scenario, day: 2, odo: 2000);
    await scenario.mount(tester);
    await openDetails(tester);
    await confirmDelete(tester, scenario);
    await tester.tap(find.text('Pulpit'));
    await tester.pumpAndSettle();
    expect(find.text('Poprzednia stacja'), findsOneWidget);
    expect(find.text('Stacja 3C'), findsNothing);
  });

  testWidgets(
    'Błąd aktualizacji zachowuje formularz, błąd usuwania zachowuje rekord; ponowienie działa',
    (tester) async {
      final scenario = memory();
      await seed(tester, scenario);
      await scenario.mount(tester);
      await openDetails(tester);
      await tapAction(tester, 'Edytuj');
      await editField(tester, 'note', 'Nie trać tej notatki');
      scenario.repository.failWrites = true;
      await saveEdit(tester, scenario);
      expect(
        find.textContaining('Nie udało się zapisać tankowania.'),
        findsOneWidget,
      );
      expect(
        tester.widget<TextField>(flow.field('note')).controller!.text,
        'Nie trać tej notatki',
      );
      scenario.repository.failWrites = false;
      await saveEdit(tester, scenario);
      scenario.repository.failWrites = true;
      await confirmDelete(tester, scenario);
      expect(
        find.text('Nie udało się usunąć tankowania. Spróbuj ponownie.'),
        findsOneWidget,
      );
      expect(scenario.controller.entries, hasLength(1));
      scenario.repository.failWrites = false;
      await confirmDelete(tester, scenario);
      expect(scenario.controller.entries, isEmpty);
    },
  );

  testWidgets(
    'Brak rekordu przy aktualizacji nie tworzy duplikatu i nie pozostawia starych szczegółów',
    (tester) async {
      final scenario = memory();
      final id = await seed(tester, scenario);
      await scenario.mount(tester);
      await openDetails(tester);
      await tapAction(tester, 'Edytuj');
      await editField(tester, 'note', 'Moje zmiany');
      await tester.runAsync(() => scenario.repository.delete(id));
      await saveEdit(tester, scenario);
      expect(find.textContaining('Ten wpis już nie istnieje.'), findsOneWidget);
      expect(
        tester.widget<TextField>(flow.field('note')).controller!.text,
        'Moje zmiany',
      );
      expect(scenario.controller.entries, isEmpty);
      await tester.tap(find.byTooltip('Wstecz'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Odrzuć zmiany'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Ten wpis już nie istnieje.'), findsOneWidget);
      expect(find.text('Stacja 3C'), findsNothing);
    },
  );

  testWidgets(
    'Brak rekordu przy usuwaniu pokazuje komunikat bez starych danych',
    (tester) async {
      final scenario = memory();
      final id = await seed(tester, scenario);
      await scenario.mount(tester);
      await openDetails(tester);
      await tester.runAsync(() => scenario.repository.delete(id));
      await confirmDelete(tester, scenario);
      expect(find.textContaining('Ten wpis już nie istnieje.'), findsOneWidget);
      expect(find.text('Stacja 3C'), findsNothing);
    },
  );

  testWidgets(
    'Ostrzeżenie o zmianach obsługuje Wstecz systemowe, kontynuację i odrzucenie',
    (tester) async {
      final scenario = memory();
      await seed(tester, scenario);
      await scenario.mount(tester);
      await openDetails(tester);
      await tapAction(tester, 'Edytuj');
      await editField(tester, 'station', 'Niezapisana stacja');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Niezapisane zmiany'), findsOneWidget);
      await tester.tap(find.text('Kontynuuj edycję'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(flow.field('station')).controller!.text,
        'Niezapisana stacja',
      );
      await tester.tap(find.byTooltip('Wstecz'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Odrzuć zmiany'));
      await tester.pumpAndSettle();
      expect(find.text('Szczegóły tankowania'), findsOneWidget);
      expect(scenario.controller.entries.single.stationName, 'Stacja 3C');
      expect(scenario.repository.updates, 0);
    },
  );

  testWidgets(
    'Formularz bez zmian wraca bez ostrzeżenia; nowy zmieniony formularz ostrzega',
    (tester) async {
      final scenario = memory();
      await scenario.mount(tester);
      await flow.openForm(tester);
      await tester.tap(find.byTooltip('Wstecz'));
      await tester.pumpAndSettle();
      expect(find.text('Niezapisane zmiany'), findsNothing);
      await flow.openForm(tester);
      await editField(tester, 'odometer', '123');
      await tester.tap(find.byTooltip('Wstecz'));
      await tester.pumpAndSettle();
      expect(find.text('Niezapisane zmiany'), findsOneWidget);
    },
  );

  testWidgets(
    'Błąd chronologii jest pod przebiegiem; poprawka umożliwia aktualizację',
    (tester) async {
      final scenario = memory();
      await seed(tester, scenario, day: 1, odo: 1000);
      await seed(tester, scenario, day: 2, odo: 2000);
      await scenario.mount(tester);
      await openDetails(tester);
      await tapAction(tester, 'Edytuj');
      await editField(tester, 'odometer', '999');
      await saveEdit(tester, scenario);
      expect(
        find.text(
          'Przebieg nie może być mniejszy niż przy wcześniejszym tankowaniu.',
        ),
        findsOneWidget,
      );
      expect(scenario.repository.updates, 0);
      await editField(tester, 'odometer', '1000');
      await saveEdit(tester, scenario);
      expect(find.text('Szczegóły tankowania'), findsOneWidget);
      expect(scenario.repository.updates, 1);
    },
  );

  for (final deletion in [false, true]) {
    testWidgets(
      'Blokada wielokrotnej ${deletion ? 'operacji usuwania' : 'aktualizacji'}',
      (tester) async {
        final scenario = memory();
        await seed(tester, scenario);
        await scenario.mount(tester);
        await openDetails(tester);
        scenario.repository.writeGate = Completer<void>();
        if (deletion) {
          await tapAction(tester, 'Usuń');
          await tester.runAsync(() async {
            await tester.tap(find.widgetWithText(FilledButton, 'Usuń'));
            await Future<void>.delayed(Duration.zero);
          });
        } else {
          await tapAction(tester, 'Edytuj');
          await editField(tester, 'note', 'Opóźniona zmiana');
          final button = find.widgetWithText(FilledButton, 'Zapisz zmiany');
          await tester.ensureVisible(button);
          await tester.pumpAndSettle();
          await tester.tapAt(tester.getCenter(button));
        }
        await tester.pumpAndSettle();
        if (deletion) {
          final button = find.widgetWithText(OutlinedButton, 'Usuń');
          expect(tester.widget<OutlinedButton>(button).onPressed, isNull);
          await tester.tap(button);
        } else {
          final button = find.widgetWithText(FilledButton, 'Zapisywanie…');
          expect(tester.widget<FilledButton>(button).onPressed, isNull);
          await tester.tapAt(tester.getCenter(button));
        }
        await tester.runAsync(() async {
          scenario.repository.writeGate!.complete();
          await scenario.controller.pendingSave;
        });
        await tester.pumpAndSettle();
        expect(
          deletion ? scenario.repository.deletes : scenario.repository.updates,
          1,
        );
        expect(scenario.controller.entries, hasLength(deletion ? 0 : 1));
      },
    );
  }

  testWidgets(
    'Potwierdzenia na małym ekranie z podwójną czcionką pozostają przewijane',
    (tester) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      });
      final scenario = memory();
      await seed(tester, scenario);
      await scenario.mount(tester);
      await openDetails(tester);
      await tapAction(tester, 'Usuń');
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Anuluj'));
      await tester.runAsync(() => tester.tap(find.text('Anuluj')));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      await tapAction(tester, 'Edytuj');
      await editField(tester, 'note', 'Niezapisana notatka');
      await tester.tap(find.byTooltip('Wstecz'));
      await tester.pumpAndSettle();
      expect(find.text('Niezapisane zmiany'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
