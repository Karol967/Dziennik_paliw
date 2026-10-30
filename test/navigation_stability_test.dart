import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fueltrack/data/app_database.dart';
import 'package:fueltrack/ui/screens/refueling_form_screen.dart';
import 'package:fueltrack/ui/screens/refueling_details_screen.dart';
import 'package:fueltrack/ui/widgets/geocoding_settings_dialog.dart';
import 'package:fueltrack/ui/widgets/month_picker_dialog.dart';
import 'package:fueltrack/ui/widgets/refueling_history_card.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fixtures/refueling_records.dart';
import 'support/app_test_harness.dart';
import 'support/fake_geocoding_service.dart';
import 'support/fake_location_service.dart';
import 'history_statistics_test.dart' show pumpScreen;
import 'refueling_flow_test.dart' as flow;
import 'refueling_crud_flow_test.dart' as crud;

Future<void> doubleTapBeforeFrame(WidgetTester tester, Finder button) async {
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  // Nowa trasa może już prawidłowo przechwytywać drugi dotyk.
  await tester.tap(button, warnIfMissed: false);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(sqfliteFfiInit);
  testWidgets('Dwa szybkie kliknięcia Dodaj otwierają jeden formularz', (
    tester,
  ) async {
    await pumpFuelTrackApp(tester);
    await doubleTapBeforeFrame(
      tester,
      find.widgetWithText(FilledButton, 'Dodaj tankowanie'),
    );
    expect(
      find.byType(RefuelingFormScreen, skipOffstage: false),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Wstecz'));
    await tester.pumpAndSettle();
    expect(find.byType(RefuelingFormScreen, skipOffstage: false), findsNothing);
  });
  for (final editing in [false, true]) {
    testWidgets(
      'Szybkie powtórzenie ${editing ? 'Edycji' : 'otwarcia szczegółów'} nie dubluje ekranów',
      (tester) async {
        final scenario = flow.Scenario(
          AppDatabase(
            factory: databaseFactoryFfi,
            databasePath: inMemoryDatabasePath,
          ),
        );
        await tester.runAsync(
          () => scenario.repository.create(refuelingRecord()),
        );
        await scenario.mount(tester);
        if (editing) {
          await crud.openDetails(tester);
          await doubleTapBeforeFrame(
            tester,
            find.widgetWithText(OutlinedButton, 'Edytuj'),
          );
          expect(
            find.byType(RefuelingFormScreen, skipOffstage: false),
            findsOneWidget,
          );
        } else {
          await tester.tap(find.text('Historia'));
          await tester.pumpAndSettle();
          await doubleTapBeforeFrame(tester, find.byType(RefuelingHistoryCard));
          expect(
            find.byType(RefuelingDetailsScreen, skipOffstage: false),
            findsOneWidget,
          );
        }
      },
    );
  }
  testWidgets('Dwa kliknięcia miesiąca nie dublują dialogu', (tester) async {
    await pumpFuelTrackApp(tester);
    await tester.tap(find.text('Statystyki'));
    await tester.pumpAndSettle();
    await doubleTapBeforeFrame(
      tester,
      find.byKey(const ValueKey('statistics-month')),
    );
    expect(find.byType(MonthPickerDialog, skipOffstage: false), findsOneWidget);
  });
  testWidgets(
    'Dwa kliknięcia ustawień adresu nie otwierają równoległych konfiguracji',
    (tester) async {
      await pumpScreen(
        tester,
        RefuelingFormScreen(
          locationService: FakeLocationService(),
          geocodingService: FakeGeocodingService(),
        ),
      );
      await doubleTapBeforeFrame(tester, find.text('Ustawienia adresu'));
      expect(
        find.byType(GeocodingSettingsDialog, skipOffstage: false),
        findsOneWidget,
      );
    },
  );
  for (final picker in [
    (key: 'refueling-date', type: DatePickerDialog),
    (key: 'refueling-time', type: TimePickerDialog),
  ]) {
    testWidgets('Szybki wybór ${picker.key} otwiera jeden dialog', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        RefuelingFormScreen(
          locationService: FakeLocationService(),
          geocodingService: FakeGeocodingService(),
        ),
      );
      await doubleTapBeforeFrame(tester, find.byKey(ValueKey(picker.key)));
      expect(find.byType(picker.type, skipOffstage: false), findsOneWidget);
    });
  }
}
