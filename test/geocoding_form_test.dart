import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:fueltrack/data/app_database.dart';
import 'package:fueltrack/models/refueling.dart';
import 'package:fueltrack/services/geocoding_service.dart';
import 'package:fueltrack/ui/controllers/location_controller.dart';
import 'package:fueltrack/ui/screens/refueling_form_screen.dart';
import 'package:fueltrack/ui/widgets/refueling_location_section.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fixtures/refueling_records.dart';
import 'refueling_flow_test.dart' as flow;
import 'refueling_crud_flow_test.dart' as crud;
import 'location_form_test.dart' as gps;
import 'support/fake_geocoding_service.dart';
import 'support/fake_location_service.dart';

LocationController location(WidgetTester tester) => tester
    .widget<RefuelingLocationSection>(find.byType(RefuelingLocationSection))
    .controller;

Future<void> openForm(
  WidgetTester tester,
  flow.Scenario scenario,
  GeocodingService service, {
  Refueling? initial,
}) async {
  unawaited(
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .push(
          MaterialPageRoute<void>(
            builder: (_) => RefuelingFormScreen(
              initialEntry: initial,
              locationService: FakeLocationService(),
              geocodingService: service,
              onSave: initial == null
                  ? scenario.controller.add
                  : scenario.controller.update,
            ),
          ),
        ),
  );
  await tester.pumpAndSettle();
}

Future<void> startAddress(WidgetTester tester) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  final button = find.byKey(const ValueKey('fetch-address'));
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pump();
}

Future<void> fetchAddress(WidgetTester tester) async {
  final controller = location(tester);
  await startAddress(tester);
  await tester.runAsync(() async => await controller.pendingAddressOperation);
  await tester.pumpAndSettle();
}

Future<void> editAddress(WidgetTester tester, String value) async {
  final field = find.byKey(const ValueKey('location-address'));
  await tester.ensureVisible(field);
  await tester.enterText(field, value);
  FocusManager.instance.primaryFocus?.unfocus();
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

  testWidgets('Adres można wpisać i zapisać bez GPS, bez zapytania HTTP', (
    tester,
  ) async {
    final scenario = memory();
    final api = FakeGeocodingService();
    await scenario.mount(tester);
    await openForm(tester, scenario, api);
    await flow.fillForm(tester);
    expect(
      tester
          .widget<OutlinedButton>(find.byKey(const ValueKey('fetch-address')))
          .onPressed,
      isNull,
    );
    await editAddress(tester, '  Ręczny adres 5B  ');
    await flow.save(tester, scenario);
    expect(api.calls, 0);
    expect(
      scenario.controller.entries.single.locationAddress,
      'Ręczny adres 5B',
    );
    expect(scenario.controller.entries.single.latitude, isNull);
  });
  testWidgets(
    'GPS → prawdziwy serwis z atrapą HTTP → ręczna poprawka → SQLite → historia i szczegóły',
    (tester) async {
      final scenario = memory();
      var calls = 0;
      final api = HttpGeocodingService(
        clientFactory: () => MockClient((_) async {
          calls++;
          return http.Response(geocodingJson, 200);
        }),
        cache: GeocodingCache(),
        policy: GeocodingRequestPolicy(interval: Duration.zero),
      );
      await scenario.mount(tester);
      await openForm(tester, scenario, api);
      await flow.fillForm(tester);
      await gps.fetch(tester);
      expect(calls, 0);
      await fetchAddress(tester);
      expect(find.text(geocodingAddress), findsOneWidget);
      await fetchAddress(tester);
      expect(calls, 1);
      expect(find.textContaining('pamięci podręcznej'), findsOneWidget);
      await editAddress(tester, 'Poprawiony adres stacji');
      await flow.save(tester, scenario);
      final stored = (await tester.runAsync(scenario.repository.getAll))!
          .single;
      expect(stored.locationAddress, 'Poprawiony adres stacji');
      expect(stored.latitude, 52.2297);
      await crud.openDetails(tester);
      expect(find.text('Poprawiony adres stacji'), findsOneWidget);
      expect(
        find.textContaining('© OpenStreetMap contributors'),
        findsOneWidget,
      );
    },
  );
  for (final kind in [
    GeocodingFailureKind.offline,
    GeocodingFailureKind.timeout,
    GeocodingFailureKind.badRequest,
    GeocodingFailureKind.rateLimited,
    GeocodingFailureKind.server,
    GeocodingFailureKind.invalidResponse,
    GeocodingFailureKind.noAddress,
  ]) {
    testWidgets(
      'Błąd $kind: zachowane adres i GPS; zapis edycji nadal działa',
      (tester) async {
        final scenario = memory();
        final saved = (await tester.runAsync(
          () => scenario.repository.create(refuelingRecord()),
        ))!;
        final api = FakeGeocodingService()
          ..error = GeocodingFailure(
            kind,
            statusCode: kind == GeocodingFailureKind.badRequest ? 400 : null,
          );
        await scenario.mount(tester);
        await openForm(tester, scenario, api, initial: saved);
        await fetchAddress(tester);
        expect(location(tester).addressFailure, kind);
        expect(location(tester).address, saved.locationAddress);
        expect(
          find.text((api.error! as GeocodingFailure).message),
          findsOneWidget,
        );
        await crud.editField(tester, 'note', 'Zapis mimo błędu API');
        await crud.saveEdit(tester, scenario);
        expect(
          scenario.controller.entries.single.locationAddress,
          saved.locationAddress,
        );
        expect(scenario.controller.entries.single.latitude, saved.latitude);
        expect(scenario.controller.entries.single.note, 'Zapis mimo błędu API');
      },
    );
  }
  testWidgets(
    'Edycja innych pól nie pobiera ani nie zmienia adresu; usunięcie adresu zachowuje GPS',
    (tester) async {
      final scenario = memory();
      final saved = (await tester.runAsync(
        () => scenario.repository.create(refuelingRecord()),
      ))!;
      final api = FakeGeocodingService();
      await scenario.mount(tester);
      await openForm(tester, scenario, api, initial: saved);
      expect(api.calls, 0);
      final remove = find.text('Usuń adres');
      await tester.ensureVisible(remove);
      await tester.tap(remove);
      await tester.pumpAndSettle();
      await crud.saveEdit(tester, scenario);
      expect(scenario.controller.entries.single.locationAddress, isNull);
      expect(scenario.controller.entries.single.latitude, saved.latitude);
      expect(api.calls, 0);
    },
  );
  testWidgets(
    'Ładowanie blokuje ponowienia, ręczna edycja wygrywa ze spóźnionym HTTP',
    (tester) async {
      final scenario = memory();
      final api = FakeGeocodingService()..gate = Completer<GeocodingResult>();
      await scenario.mount(tester);
      await openForm(tester, scenario, api);
      await gps.fetch(tester);
      await startAddress(tester);
      final controller = location(tester);
      final pending = controller.pendingAddressOperation;
      expect(find.text('Pobieranie adresu…'), findsOneWidget);
      expect(
        tester
            .widget<OutlinedButton>(find.byKey(const ValueKey('fetch-address')))
            .onPressed,
        isNull,
      );
      controller.fetchAddress();
      expect(api.calls, 1);
      await editAddress(tester, 'Mój nowszy adres');
      api.gate!.complete(api.result);
      await pending;
      await tester.pumpAndSettle();
      expect(controller.address, 'Mój nowszy adres');
    },
  );
  testWidgets(
    'Zapis podczas HTTP nie czeka na serwer i nie dopisuje późnego adresu',
    (tester) async {
      final scenario = memory();
      final api = FakeGeocodingService()..gate = Completer<GeocodingResult>();
      await scenario.mount(tester);
      await openForm(tester, scenario, api);
      await flow.fillForm(tester);
      await gps.fetch(tester);
      await startAddress(tester);
      final pending = location(tester).pendingAddressOperation;
      // W trakcie ładowania spinner celowo się nie uspokaja przed kliknięciem.
      final save = find.widgetWithText(FilledButton, 'Zapisz tankowanie');
      await tester.ensureVisible(save);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.runAsync(() async {
        await tester.tap(save);
        await scenario.controller.pendingSave;
      });
      await tester.pumpAndSettle();
      expect(scenario.controller.entries.single.locationAddress, isNull);
      expect(scenario.controller.entries.single.latitude, 52.2297);
      api.gate!.complete(api.result);
      await pending;
      await tester.pumpAndSettle();
      expect(scenario.controller.entries.single.locationAddress, isNull);
      expect(api.disposed, isTrue);
    },
  );
  testWidgets(
    'Wyjście z formularza anuluje HTTP; późna odpowiedź nie aktualizuje widoku',
    (tester) async {
      final scenario = memory();
      final api = FakeGeocodingService()..gate = Completer<GeocodingResult>();
      await scenario.mount(tester);
      await openForm(tester, scenario, api);
      await gps.fetch(tester);
      await startAddress(tester);
      final pending = location(tester).pendingAddressOperation;
      await tester.tap(find.byTooltip('Wstecz'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Odrzuć zmiany'));
      await tester.pumpAndSettle();
      api.gate!.complete(api.result);
      await pending;
      await tester.pumpAndSettle();
      expect(find.byType(RefuelingFormScreen), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'Ustawienia pozwalają zmienić endpoint i wyłączyć API, bez wysyłania HTTP',
    (tester) async {
      final scenario = memory();
      final api = FakeGeocodingService();
      await scenario.mount(tester);
      await openForm(tester, scenario, api);
      final settings = find.text('Ustawienia adresu');
      await tester.ensureVisible(settings);
      await tester.tap(settings);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('geocoding-endpoint')),
        'https://demo.example/reverse',
      );
      await tester.tap(find.byType(SwitchListTile).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Zapisz ustawienia'));
      await tester.pumpAndSettle();
      expect(api.config.enabled, isFalse);
      expect(api.config.endpoint.host, 'demo.example');
      expect(api.calls, 0);
    },
  );
  testWidgets(
    'Adres, błędy i atrybucja są czytelne na małym ekranie z dużą czcionką',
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
      final api = FakeGeocodingService()
        ..error = const GeocodingFailure(GeocodingFailureKind.offline);
      await scenario.mount(tester);
      await openForm(tester, scenario, api);
      await gps.fetch(tester);
      await fetchAddress(tester);
      await tester.ensureVisible(
        find.textContaining('© OpenStreetMap contributors'),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}
