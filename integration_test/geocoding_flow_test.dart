import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';
import 'package:fueltrack/app.dart';
import 'package:fueltrack/data/app_database.dart';
import 'package:fueltrack/data/geocoding_settings_store.dart';
import 'package:fueltrack/data/refueling_repository.dart';
import 'package:fueltrack/services/geocoding_service.dart';
import 'package:fueltrack/services/geocoding_settings.dart';
import 'package:fueltrack/ui/screens/refueling_form_screen.dart';

import '../test/support/fake_location_service.dart';
import '../test/support/fake_geocoding_service.dart'
    show geocodingJson, geocodingAddress;
import 'refueling_crud_test.dart'
    show TrackingController, enter, action, submit, remove;
import 'statistics_flow_test.dart' show openDetails;
import 'location_flow_test.dart' as gps show fetch;

Future<void> enterAddress(WidgetTester tester, String value) async {
  final field = find.byKey(const ValueKey('location-address'));
  await tester.ensureVisible(field);
  await tester.enterText(field, value);
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.testTextInput.register();
  const phase = String.fromEnvironment(
    'FUELTRACK_TEST_PHASE',
    defaultValue: 'create',
  );
  const run = String.fromEnvironment('FUELTRACK_TEST_RUN');
  testWidgets('Izolowany Android: HTTP, adres i SQLite — $phase', (
    tester,
  ) async {
    if (appFlavor != 'integration') {
      throw StateError('Wymagany osobny pakiet --flavor integration.');
    }
    if (!RegExp(r'^[0-9]{10,20}$').hasMatch(run) ||
        !['create', 'verify', 'offline'].contains(phase)) {
      throw ArgumentError('Niepoprawne parametry testu.');
    }
    final key = phase == 'offline' ? 'offline' : 'persist';
    final filename = 'fueltrack_test_5b_${run}_$key.db';
    final databasePath = path.join(await getDatabasesPath(), filename);
    final settingsFile = File('$databasePath.geocoding.json');
    final store = FileGeocodingSettingsStore(file: () async => settingsFile);
    final database = AppDatabase(databasePath: databasePath);
    final repository = RefuelingRepository(database);
    final controller = TrackingController(repository);
    try {
      await controller.load();
      await tester.pumpWidget(FuelTrackApp(controller: controller));
      await tester.pumpAndSettle();
      if (phase == 'verify') {
        expect(
          controller.entries.single.locationAddress,
          '$geocodingAddress (poprawione)',
        );
        expect(controller.entries.single.latitude, 52.2297);
        expect((await store.read()).enabled, isFalse);
        expect((await store.read()).endpoint.host, 'demo.example');
        await openDetails(tester);
        expect(find.text('$geocodingAddress (poprawione)'), findsOneWidget);
        await action(tester, 'Edytuj');
        await enter(tester, 'note', 'Odczyt adresu po restarcie');
        await submit(tester, controller, 'Zapisz zmiany');
        expect(
          controller.entries.single.locationAddress,
          '$geocodingAddress (poprawione)',
        );
        expect(controller.entries.single.latitude, 52.2297);
      } else {
        expect(controller.entries, isEmpty);
        var requests = 0;
        if (phase == 'offline') {
          // Zarezerwowana domena .invalid. Nawet przy omyłkowo włączonej sieci
          // nie kieruje zapytania do żadnego publicznego API.
          await store.write(
            GeocodingSettings(
              endpoint: Uri.parse('https://fueltrack-offline.invalid/reverse'),
            ),
          );
        }
        final api = HttpGeocodingService(
          store: store,
          cache: GeocodingCache(),
          policy: GeocodingRequestPolicy(),
          clientFactory: phase == 'offline'
              ? null
              : () => MockClient((request) async {
                  requests++;
                  expect(request.url.scheme, 'https');
                  await Future<void>.delayed(const Duration(milliseconds: 400));
                  return http.Response(geocodingJson, 200);
                }),
        );
        unawaited(
          tester
              .state<NavigatorState>(find.byType(Navigator))
              .push(
                MaterialPageRoute<void>(
                  builder: (_) => RefuelingFormScreen(
                    locationService: FakeLocationService(),
                    geocodingService: api,
                    onSave: controller.add,
                  ),
                ),
              ),
        );
        await tester.pumpAndSettle();
        await enter(tester, 'odometer', '125000');
        await enter(tester, 'liters', '42,501');
        await enter(tester, 'price-per-liter', '6,49');
        await enter(tester, 'station', 'Tylko izolowany test adresu 5B');
        final location = await gps.fetch(tester);
        final button = find.byKey(const ValueKey('fetch-address'));
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pump();
        expect(location.addressLoading, isTrue);
        expect(tester.widget<OutlinedButton>(button).onPressed, isNull);
        await location.pendingAddressOperation;
        await tester.pumpAndSettle();
        if (phase == 'offline') {
          expect(
            location.addressFailure,
            GeocodingFailureKind.offline,
            reason: location.addressMessage,
          );
          expect(location.fix!.latitude, 52.2297);
          await enterAddress(tester, 'Adres ręczny bez internetu');
        } else {
          expect(
            location.addressFailure,
            isNull,
            reason: location.addressMessage,
          );
          expect(find.text(geocodingAddress), findsOneWidget);
          await tester.ensureVisible(button);
          await tester.tap(button);
          await tester.pump();
          await location.pendingAddressOperation;
          await tester.pumpAndSettle();
          expect(requests, 1);
          expect(find.textContaining('pamięci podręcznej'), findsOneWidget);
          await enterAddress(tester, '$geocodingAddress (poprawione)');
        }
        await submit(tester, controller, 'Zapisz tankowanie');
        expect(controller.entries.single.latitude, 52.2297);
        expect(
          controller.entries.single.locationAddress,
          phase == 'offline'
              ? 'Adres ręczny bez internetu'
              : '$geocodingAddress (poprawione)',
        );
        await openDetails(tester);
        expect(
          find.text(controller.entries.single.locationAddress!),
          findsOneWidget,
        );
        if (phase == 'offline') {
          await action(tester, 'Edytuj');
          await enter(tester, 'note', 'Edycja offline');
          await submit(tester, controller, 'Zapisz zmiany');
          expect(
            controller.entries.single.locationAddress,
            'Adres ręczny bez internetu',
          );
          await remove(tester, controller);
          expect(controller.entries, isEmpty);
          await tester.tap(find.text('Statystyki'));
          await tester.pumpAndSettle();
          expect(
            find.text('Twój dziennik jest jeszcze pusty.'),
            findsOneWidget,
          );
        } else {
          await store.write(
            GeocodingSettings(
              endpoint: Uri.parse('https://demo.example/reverse'),
              enabled: false,
            ),
          );
        }
      }
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      await database.close();
      if (phase != 'create' && path.basename(databasePath) == filename) {
        await deleteDatabase(databasePath);
        if (await settingsFile.exists()) await settingsFile.delete();
      }
    }
  });
}
