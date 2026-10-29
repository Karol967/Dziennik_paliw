import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:fueltrack/app.dart';
import 'package:fueltrack/data/app_database.dart';
import 'package:fueltrack/data/refueling_repository.dart';
import 'package:fueltrack/services/location_service.dart';
import 'package:fueltrack/ui/controllers/location_controller.dart';
import 'package:fueltrack/ui/widgets/refueling_location_section.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

import 'refueling_crud_test.dart'
    show TrackingController, enter, action, submit;
import 'statistics_flow_test.dart' show openDetails;

Future<LocationController> fetch(WidgetTester tester) async {
  final controller = tester
      .widget<RefuelingLocationSection>(find.byType(RefuelingLocationSection))
      .controller;
  final button = find.byKey(const ValueKey('fetch-location'));
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pump();
  debugPrint('FUELTRACK_GPS_REQUEST_STARTED');
  await controller.pendingOperation;
  await tester.pumpAndSettle();
  return controller;
}

Future<void> acceptPending(
  WidgetTester tester,
  LocationController controller,
) async {
  if (controller.pendingFix != null) {
    final button = find.text('Użyj tego pomiaru');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
  }
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.testTextInput.register();
  const scenario = String.fromEnvironment(
    'FUELTRACK_GPS_CASE',
    defaultValue: 'create',
  );
  const run = String.fromEnvironment('FUELTRACK_TEST_RUN');
  testWidgets('Izolowany Android GPS — $scenario', (tester) async {
    if (appFlavor != 'integration') {
      throw StateError('Test wymaga osobnego pakietu --flavor integration.');
    }
    if (!RegExp(r'^[0-9]{10,20}$').hasMatch(run) ||
        ![
          'create',
          'verify',
          'denied',
          'forever',
          'disabled',
          'approximate',
        ].contains(scenario)) {
      throw ArgumentError('Niepoprawne parametry testu.');
    }
    final key = scenario == 'create' || scenario == 'verify'
        ? 'persist'
        : scenario;
    final filename = 'fueltrack_test_5a_${run}_$key.db';
    final databasePath = path.join(await getDatabasesPath(), filename);
    final database = AppDatabase(databasePath: databasePath);
    final repository = RefuelingRepository(database);
    final controller = TrackingController(repository);
    try {
      await controller.load();
      expect(controller.error, isNull);
      await tester.pumpWidget(FuelTrackApp(controller: controller));
      await tester.pumpAndSettle();
      if (scenario == 'verify') {
        final saved = controller.entries.single;
        expect(saved.latitude, closeTo(52.2297, 0.001));
        expect(saved.longitude, closeTo(21.0122, 0.001));
        expect(saved.note, 'Edycja bez nowego pomiaru');
        await openDetails(tester);
        await action(tester, 'Edytuj');
        final gps = tester
            .widget<RefuelingLocationSection>(
              find.byType(RefuelingLocationSection),
            )
            .controller;
        expect(gps.fix!.latitude, saved.latitude);
        expect(gps.loading, isFalse);
        await enter(tester, 'note', 'Odczyt po restarcie bez uprawnień GPS');
        await submit(tester, controller, 'Zapisz zmiany');
        expect(controller.entries.single.latitude, saved.latitude);
      } else {
        expect(controller.entries, isEmpty);
        final add = find.widgetWithText(FilledButton, 'Dodaj tankowanie');
        await tester.ensureVisible(add);
        await tester.tap(add);
        await tester.pumpAndSettle();
        await enter(tester, 'odometer', '125000');
        await enter(tester, 'liters', '42,501');
        await enter(tester, 'price-per-liter', '6,49');
        await enter(tester, 'station', 'Wyłącznie test GPS 5A');
        var gps = await fetch(tester);
        if (scenario == 'denied' || scenario == 'forever') {
          expect(
            gps.failure,
            scenario == 'denied'
                ? LocationFailureKind.denied
                : LocationFailureKind.deniedForever,
          );
          expect(gps.fix, isNull);
          if (scenario == 'forever') {
            expect(find.text('Ustawienia aplikacji'), findsOneWidget);
          }
          await submit(tester, controller, 'Zapisz tankowanie');
          expect(controller.entries.single.latitude, isNull);
        } else {
          if (scenario == 'disabled') {
            expect(gps.failure, LocationFailureKind.disabled);
            expect(find.text('Ustawienia lokalizacji'), findsOneWidget);
            debugPrint('FUELTRACK_GPS_WAIT_ENABLE');
            final deadline = DateTime.now().add(const Duration(seconds: 60));
            while (!await Geolocator.isLocationServiceEnabled() &&
                DateTime.now().isBefore(deadline)) {
              await Future<void>.delayed(const Duration(milliseconds: 300));
            }
            expect(await Geolocator.isLocationServiceEnabled(), isTrue);
            gps = await fetch(tester);
          }
          expect(gps.failure, isNull, reason: gps.message);
          if (scenario == 'approximate') {
            expect(gps.pendingFix, isNotNull);
            expect(gps.pendingFix!.approximate, isTrue);
            expect(gps.fix, isNull);
          }
          await acceptPending(tester, gps);
          expect(gps.fix, isNotNull);
          if (scenario != 'approximate') {
            expect(gps.fix!.latitude, closeTo(52.2297, 0.001));
            expect(gps.fix!.longitude, closeTo(21.0122, 0.001));
          }
          final latitude = gps.fix!.latitude;
          final longitude = gps.fix!.longitude;
          await submit(tester, controller, 'Zapisz tankowanie');
          expect(controller.entries.single.latitude, latitude);
          expect(controller.entries.single.longitude, longitude);
          final id = controller.entries.single.id;
          await openDetails(tester);
          expect(
            find.text(latitude.toString().replaceAll('.', ',')),
            findsOneWidget,
          );
          await action(tester, 'Edytuj');
          expect(
            tester
                .widget<RefuelingLocationSection>(
                  find.byType(RefuelingLocationSection),
                )
                .controller
                .loading,
            isFalse,
          );
          await enter(tester, 'note', 'Edycja bez nowego pomiaru');
          await submit(tester, controller, 'Zapisz zmiany');
          expect(controller.entries.single.id, id);
          expect(controller.entries.single.latitude, latitude);
          expect(controller.entries.single.longitude, longitude);
        }
      }
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      await database.close();
      if (scenario != 'create' && path.basename(databasePath) == filename) {
        await deleteDatabase(databasePath);
      }
    }
  });
}
