import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fueltrack/data/app_database.dart';
import 'package:fueltrack/models/refueling.dart';
import 'package:fueltrack/services/location_service.dart';
import 'package:fueltrack/ui/screens/refueling_form_screen.dart';
import 'package:fueltrack/ui/widgets/refueling_location_section.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fixtures/refueling_records.dart';
import 'refueling_flow_test.dart' as flow;
import 'refueling_crud_flow_test.dart' as crud;
import 'history_statistics_test.dart' show pumpScreen;
import 'support/fake_location_service.dart';

Future<void> openGpsForm(
  WidgetTester tester,
  flow.Scenario scenario,
  FakeLocationService service, {
  Refueling? initial,
}) async {
  unawaited(
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .push(
          MaterialPageRoute<void>(
            builder: (context) => RefuelingFormScreen(
              locationService: service,
              initialEntry: initial,
              onSave: initial == null
                  ? scenario.controller.add
                  : scenario.controller.update,
            ),
          ),
        ),
  );
  await tester.pumpAndSettle();
}

Future<void> fetch(WidgetTester tester) async {
  final section = tester.widget<RefuelingLocationSection>(
    find.byType(RefuelingLocationSection),
  );
  final button = find.byKey(const ValueKey('fetch-location'));
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    await tester.tap(button);
    await section.controller.pendingOperation;
  });
  await tester.pumpAndSettle();
}

Future<void> startFetch(WidgetTester tester) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  final button = find.byKey(const ValueKey('fetch-location'));
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pump();
}

void main() {
  setUpAll(sqfliteFfiInit);
  flow.Scenario memory() => flow.Scenario(
    AppDatabase(
      factory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    ),
  );

  testWidgets(
    'Pobranie na żądanie → zapis GPS → historia i szczegóły z SQLite',
    (tester) async {
      final scenario = memory();
      final service = FakeLocationService()
        ..result = LocationFix(
          latitude: 52.2297,
          longitude: 21.0122,
          accuracyMeters: 0.2,
        );
      await scenario.mount(tester);
      await openGpsForm(tester, scenario, service);
      expect(service.calls, 0);
      await flow.fillForm(tester);
      await fetch(tester);
      expect(
        find.textContaining('Szerokość geograficzna: 52,229700'),
        findsOneWidget,
      );
      // Prezentacja nie zaokrągla dodatniego błędu do pozornie dokładnych 0 m.
      expect(find.text('Szacowana dokładność: ± 1 m'), findsOneWidget);
      await flow.save(tester, scenario);
      final stored = (await tester.runAsync(scenario.repository.getAll))!
          .single;
      expect(stored.latitude, 52.2297);
      expect(stored.longitude, 21.0122);
      await crud.openDetails(tester);
      expect(find.text('52,2297'), findsOneWidget);
      expect(find.text('21,0122'), findsOneWidget);
    },
  );

  testWidgets(
    'Tankowanie można zapisać bez GPS i bez jakiegokolwiek żądania lokalizacji',
    (tester) async {
      final scenario = memory();
      final service = FakeLocationService();
      await scenario.mount(tester);
      await openGpsForm(tester, scenario, service);
      await flow.fillForm(tester);
      await flow.save(tester, scenario);
      expect(service.calls, 0);
      expect(scenario.controller.entries.single.latitude, isNull);
      expect(scenario.controller.entries.single.longitude, isNull);
    },
  );

  testWidgets(
    'Edycja nie pobiera GPS automatycznie; błąd zachowuje lokalizację, ponowny pomiar ją aktualizuje',
    (tester) async {
      final scenario = memory();
      final service = FakeLocationService();
      final original = (await tester.runAsync(
        () => scenario.repository.create(
          refuelingRecord(refueledAtUtc: DateTime.utc(2025)),
        ),
      ))!;
      await scenario.mount(tester);
      await openGpsForm(tester, scenario, service, initial: original);
      expect(service.calls, 0);
      expect(find.text(original.locationAddress!), findsOneWidget);
      service.error = const LocationFailure(LocationFailureKind.timeout);
      await fetch(tester);
      await crud.editField(tester, 'note', 'Zmiana notatki bez zmiany GPS');
      await crud.saveEdit(tester, scenario);
      final preserved = scenario.controller.entries.single;
      expect(preserved.id, original.id);
      expect(preserved.latitude, original.latitude);
      expect(preserved.locationAddress, original.locationAddress);
      service.error = null;
      service.result = LocationFix(
        latitude: 51.1,
        longitude: 19.2,
        accuracyMeters: 10,
      );
      await openGpsForm(tester, scenario, service, initial: preserved);
      await fetch(tester);
      await crud.saveEdit(tester, scenario);
      expect(scenario.controller.entries.single.latitude, 51.1);
      expect(scenario.controller.entries.single.longitude, 19.2);
      expect(scenario.controller.entries.single.locationAddress, isNull);
      expect(scenario.controller.entries.single.id, original.id);
    },
  );

  testWidgets('Usunięcie lokalizacji zmienia wpis dopiero po zapisie', (
    tester,
  ) async {
    final scenario = memory();
    final service = FakeLocationService();
    final original = (await tester.runAsync(
      () => scenario.repository.create(
        refuelingRecord(refueledAtUtc: DateTime.utc(2025)),
      ),
    ))!;
    await scenario.mount(tester);
    await openGpsForm(tester, scenario, service, initial: original);
    final remove = find.widgetWithText(TextButton, 'Usuń lokalizację');
    await tester.ensureVisible(remove);
    await tester.tap(remove);
    await tester.pumpAndSettle();
    expect(find.text('Nie dodano lokalizacji'), findsOneWidget);
    expect(scenario.controller.entries.single.latitude, original.latitude);
    await crud.saveEdit(tester, scenario);
    expect(scenario.controller.entries.single.latitude, isNull);
    expect(scenario.controller.entries.single.longitude, isNull);
    expect(scenario.controller.entries.single.locationAddress, isNull);
  });

  for (final kind in [
    LocationFailureKind.denied,
    LocationFailureKind.deniedForever,
    LocationFailureKind.disabled,
    LocationFailureKind.timeout,
    LocationFailureKind.unavailable,
  ]) {
    testWidgets('Polski błąd $kind i odpowiednie ustawienia', (tester) async {
      final service = FakeLocationService()..error = LocationFailure(kind);
      await pumpScreen(tester, RefuelingFormScreen(locationService: service));
      await fetch(tester);
      expect(find.text(LocationFailure(kind).message), findsOneWidget);
      if (kind == LocationFailureKind.deniedForever) {
        final settings = find.text('Ustawienia aplikacji');
        await tester.ensureVisible(settings);
        await tester.tap(settings);
        await tester.pumpAndSettle();
        expect(service.appSettings, 1);
      }
      if (kind == LocationFailureKind.disabled) {
        final settings = find.text('Ustawienia lokalizacji');
        await tester.ensureVisible(settings);
        await tester.tap(settings);
        await tester.pumpAndSettle();
        expect(service.locationSettings, 1);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Odmowa uprawnienia nie blokuje zapisu poprawnego tankowania', (
    tester,
  ) async {
    final scenario = memory();
    final service = FakeLocationService()
      ..error = const LocationFailure(LocationFailureKind.denied);
    await scenario.mount(tester);
    await openGpsForm(tester, scenario, service);
    await flow.fillForm(tester);
    await fetch(tester);
    await flow.save(tester, scenario);
    expect(scenario.controller.entries, hasLength(1));
    expect(scenario.controller.entries.single.latitude, isNull);
  });

  testWidgets(
    'Przybliżony pomiar nie zastępuje poprzedniego bez potwierdzenia',
    (tester) async {
      final scenario = memory();
      final service = FakeLocationService()
        ..result = LocationFix(
          latitude: 51,
          longitude: 19,
          accuracyMeters: 1500,
          approximate: true,
        );
      final original = (await tester.runAsync(
        () => scenario.repository.create(
          refuelingRecord(refueledAtUtc: DateTime.utc(2025)),
        ),
      ))!;
      await scenario.mount(tester);
      await openGpsForm(tester, scenario, service, initial: original);
      await fetch(tester);
      var controller = tester
          .widget<RefuelingLocationSection>(
            find.byType(RefuelingLocationSection),
          )
          .controller;
      expect(controller.fix!.latitude, original.latitude);
      expect(find.textContaining('Może wskazywać okolicę'), findsOneWidget);
      await tester.ensureVisible(find.text('Odrzuć pomiar'));
      await tester.tap(find.text('Odrzuć pomiar'));
      await tester.pumpAndSettle();
      expect(controller.fix!.latitude, original.latitude);
      await fetch(tester);
      await tester.ensureVisible(find.text('Użyj tego pomiaru'));
      await tester.tap(find.text('Użyj tego pomiaru'));
      await tester.pumpAndSettle();
      expect(controller.fix!.latitude, 51);
      await crud.saveEdit(tester, scenario);
      expect(scenario.controller.entries.single.latitude, 51);
    },
  );

  testWidgets(
    'Powtórne kliknięcie jest blokowane, anulowanie i wyjście ignorują późny wynik',
    (tester) async {
      final scenario = memory();
      final service = FakeLocationService()
        ..gate = Completer<LocationFix>()
        ..completeOnCancel = false;
      await scenario.mount(tester);
      await openGpsForm(tester, scenario, service);
      await flow.fillForm(tester);
      final controller = tester
          .widget<RefuelingLocationSection>(
            find.byType(RefuelingLocationSection),
          )
          .controller;
      final button = find.byKey(const ValueKey('fetch-location'));
      await startFetch(tester);
      expect(tester.widget<OutlinedButton>(button).onPressed, isNull);
      controller.fetch();
      expect(service.calls, 1);
      await tester.tap(find.byTooltip('Wstecz'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Odrzuć zmiany'));
      await tester.pumpAndSettle();
      service.gate!.complete(service.result);
      await tester.runAsync(() => controller.pendingOperation!);
      await tester.pumpAndSettle();
      expect(scenario.controller.entries, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Zapis podczas oczekiwania anuluje GPS i zapisuje tankowanie bez pozycji',
    (tester) async {
      final scenario = memory();
      final service = FakeLocationService()..gate = Completer<LocationFix>();
      await scenario.mount(tester);
      await openGpsForm(tester, scenario, service);
      await flow.fillForm(tester);
      await startFetch(tester);
      final save = find.widgetWithText(FilledButton, 'Zapisz tankowanie');
      await tester.ensureVisible(save);
      await tester.runAsync(() async {
        await tester.tap(save);
        await tester.pump();
        await scenario.controller.pendingSave;
      });
      await tester.pumpAndSettle();
      expect(scenario.controller.entries.single.latitude, isNull);
      expect(service.cancels, greaterThanOrEqualTo(1));
    },
  );

  testWidgets(
    'Tło anuluje pobieranie; systemowe pytanie inactive i powrót nie uruchamiają dodatkowych pomiarów',
    (tester) async {
      final service = FakeLocationService()..gate = Completer<LocationFix>();
      await pumpScreen(tester, RefuelingFormScreen(locationService: service));
      await startFetch(tester);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(service.cancels, 0);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pumpAndSettle();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(service.calls, 1);
      expect(service.cancels, 1);
    },
  );

  testWidgets('Sekcja GPS z dużą czcionką i słabym pomiarem jest przewijana', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });
    final service = FakeLocationService()
      ..result = LocationFix(
        latitude: 52.2297,
        longitude: 21.0122,
        accuracyMeters: 1500,
        approximate: true,
      );
    await pumpScreen(tester, RefuelingFormScreen(locationService: service));
    await fetch(tester);
    expect(find.text('Użyj tego pomiaru'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
