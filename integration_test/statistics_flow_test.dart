import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:fueltrack/app.dart';
import 'package:fueltrack/data/app_database.dart';
import 'package:fueltrack/data/refueling_repository.dart';
import 'package:fueltrack/models/fuel_type.dart';
import 'package:fueltrack/models/refueling.dart';
import 'package:fueltrack/ui/widgets/summary_metric_card.dart';
import 'package:fueltrack/ui/widgets/refueling_history_card.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

import 'refueling_crud_test.dart'
    show TrackingController, enter, action, submit, remove;

String? metric(WidgetTester tester, String key) =>
    tester.widget<SummaryMetricCard>(find.byKey(ValueKey(key))).value;
Finder scopedText(String key, String text) => find.descendant(
  of: find.byKey(ValueKey(key)),
  matching: find.text(text, findRichText: true),
);

Future<void> selectFuel(
  WidgetTester tester,
  String currentCode,
  String label,
) async {
  final button = find.byKey(ValueKey('statistics-fuel-$currentCode'));
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

Future<void> openDetails(WidgetTester tester) async {
  await tester.tap(find.text('Historia'));
  await tester.pumpAndSettle();
  await tester.tap(find.byType(RefuelingHistoryCard).first);
  await tester.pumpAndSettle();
}

Future<void> previousMonth(WidgetTester tester) async {
  final previous = DateTime(DateTime.now().year, DateTime.now().month - 1);
  final selector = find.byKey(const ValueKey('statistics-month'));
  await tester.ensureVisible(selector);
  await tester.tap(selector);
  await tester.pumpAndSettle();
  if (previous.year < DateTime.now().year) {
    await tester.tap(find.byTooltip('Poprzedni rok'));
    await tester.pump();
  }
  const names = [
    'Styczeń',
    'Luty',
    'Marzec',
    'Kwiecień',
    'Maj',
    'Czerwiec',
    'Lipiec',
    'Sierpień',
    'Wrzesień',
    'Październik',
    'Listopad',
    'Grudzień',
  ];
  await tester.ensureVisible(find.text(names[previous.month - 1]));
  await tester.tap(find.text(names[previous.month - 1]));
  await tester.tap(find.widgetWithText(FilledButton, 'Wybierz'));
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
  testWidgets(
    'Izolowany Android: koszty, statystyki, paliwa i restart — $phase',
    (tester) async {
      if (appFlavor != 'integration') {
        throw StateError('Wymagany osobny pakiet --flavor integration.');
      }
      if (!RegExp(r'^[0-9]{10,20}$').hasMatch(run) ||
          !['create', 'verify', 'deleted'].contains(phase)) {
        throw ArgumentError('Nieprawidłowe parametry testu.');
      }
      final filename = 'fueltrack_test_4b_$run.db';
      final databasePath = path.join(await getDatabasesPath(), filename);
      final database = AppDatabase(databasePath: databasePath);
      final repository = RefuelingRepository(database);
      final controller = TrackingController(repository);
      try {
        if (phase == 'create') {
          expect(await repository.getAll(), isEmpty);
          final now = DateTime.now();
          Refueling seed(
            int day,
            int odo,
            int ml,
            int price,
            FuelType fuel, {
            bool full = true,
          }) => Refueling(
            refueledAtUtc: DateTime.utc(now.year, now.month - 1, day, 12),
            utcOffsetMinutes: 0,
            odometerKm: odo,
            volumeMl: ml,
            pricePerLiterGrosz: price,
            fuelType: fuel,
            fullTank: full,
            stationName: 'Wyłącznie test 4B $day',
          );
          for (final entry in [
            seed(1, 9000, 30000, 300, FuelType.lpg),
            seed(2, 9500, 30000, 300, FuelType.lpg),
            seed(10, 10000, 45000, 600, FuelType.petrol),
            seed(11, 10200, 15000, 600, FuelType.petrol, full: false),
          ]) {
            await repository.create(entry);
          }
        }
        await controller.load();
        expect(controller.error, isNull);
        await tester.pumpWidget(FuelTrackApp(controller: controller));
        await tester.pumpAndSettle();
        if (phase == 'create') {
          final add = find.widgetWithText(FilledButton, 'Dodaj tankowanie');
          await tester.ensureVisible(add);
          await tester.tap(add);
          await tester.pumpAndSettle();
          await enter(tester, 'odometer', '10500');
          await enter(tester, 'liters', '25,000');
          await enter(tester, 'price-per-liter', '7.00');
          await enter(tester, 'station', 'Formularz 4B');
          await tester.ensureVisible(find.byType(SwitchListTile));
          await tester.tap(find.byType(SwitchListTile));
          await tester.pumpAndSettle();
          expect(scopedText('form-total-cost', '175,00 zł'), findsOneWidget);
          await submit(tester, controller, 'Zapisz tankowanie');
          expect(
            scopedText('dashboard-month-spending', '175,00 zł'),
            findsOneWidget,
          );
          expect(metric(tester, 'dashboard-consumption'), isNull);
          expect(metric(tester, 'dashboard-cost-100'), '≈ 35,50');
          final id = controller.entries.first.id;
          await openDetails(tester);
          expect(find.text('175,00 zł'), findsOneWidget);
          await action(tester, 'Edytuj');
          await enter(tester, 'liters', '35');
          expect(scopedText('form-total-cost', '245,00 zł'), findsOneWidget);
          await submit(tester, controller, 'Zapisz zmiany');
          expect(find.text('245,00 zł'), findsOneWidget);
          expect(controller.entries.first.id, id);
          expect(controller.entries, hasLength(5));
          await tester.tap(find.byTooltip('Wstecz'));
          await tester.pumpAndSettle();
          expect(find.text('245,00 zł'), findsOneWidget);
        }
        if (phase != 'deleted') {
          await tester.tap(find.text('Statystyki'));
          await tester.pumpAndSettle();
          expect(
            scopedText('statistics-total-spending', '785,00 zł'),
            findsOneWidget,
          );
          expect(metric(tester, 'statistics-total-volume'), '155,000');
          expect(metric(tester, 'statistics-total-count'), '5');
          expect(metric(tester, 'statistics-weighted-price'), '5,06');
          expect(metric(tester, 'statistics-month-spending'), '245,00');
          expect(metric(tester, 'statistics-consumption'), '10,00');
          expect(metric(tester, 'statistics-cost-100'), '≈ 67,00');
          await selectFuel(tester, 'petrol', 'LPG');
          expect(metric(tester, 'statistics-consumption'), '6,00');
          expect(metric(tester, 'statistics-cost-100'), '≈ 18,00');
          await selectFuel(tester, 'lpg', 'Diesel');
          expect(metric(tester, 'statistics-consumption'), isNull);
          await selectFuel(tester, 'diesel', 'Benzyna');
          if (phase == 'create') {
            await previousMonth(tester);
            expect(metric(tester, 'statistics-month-spending'), '540,00');
            expect(metric(tester, 'statistics-month-count'), '4');
            expect(metric(tester, 'statistics-month-volume'), '120,000');
          } else {
            await openDetails(tester);
            await remove(tester, controller);
            await tester.tap(find.text('Statystyki'));
            await tester.pumpAndSettle();
            expect(
              scopedText('statistics-total-spending', '540,00 zł'),
              findsOneWidget,
            );
            expect(
              metric(tester, 'statistics-consumption'),
              isNull,
            ); // Wybrana benzyna.
            expect(metric(tester, 'statistics-cost-100'), isNull);
            expect(metric(tester, 'statistics-month-spending'), '0,00');
            await tester.tap(find.text('Pulpit'));
            await tester.pumpAndSettle();
            expect(
              metric(tester, 'dashboard-consumption'),
              '6,00',
            ); // Pozostał poprawny LPG.
            expect(metric(tester, 'dashboard-cost-100'), '≈ 18,00');
          }
        } else {
          expect(controller.entries, hasLength(4));
          expect(metric(tester, 'dashboard-consumption'), '6,00');
          await tester.tap(find.text('Statystyki'));
          await tester.pumpAndSettle();
          expect(
            scopedText('statistics-total-spending', '540,00 zł'),
            findsOneWidget,
          );
          expect(metric(tester, 'statistics-consumption'), '6,00');
          await selectFuel(tester, 'lpg', 'Benzyna');
          expect(metric(tester, 'statistics-consumption'), isNull);
        }
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        controller.dispose();
        await database.close();
        if (phase == 'deleted' && path.basename(databasePath) == filename) {
          await deleteDatabase(databasePath);
        }
      }
    },
  );
}
