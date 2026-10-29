import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:fueltrack/app.dart';
import 'package:fueltrack/data/app_database.dart';
import 'package:fueltrack/data/refueling_repository.dart';
import 'package:fueltrack/models/refueling.dart';
import 'package:fueltrack/models/fuel_type.dart';
import 'package:fueltrack/ui/controllers/refueling_controller.dart';
import 'package:fueltrack/ui/widgets/refueling_history_card.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

class _Controller extends RefuelingController {
  _Controller(super.repository);
  Future<void>? pendingSave;
  @override
  Future<void> add(Refueling entry) => pendingSave = super.add(entry);
}

Finder field(String name) => find.descendant(
  of: find.byKey(ValueKey(name)),
  matching: find.byType(TextField),
);

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.testTextInput.register();
  const phase = String.fromEnvironment(
    'FUELTRACK_TEST_PHASE',
    defaultValue: 'create',
  );
  const run = String.fromEnvironment(
    'FUELTRACK_TEST_RUN',
    defaultValue: 'manual',
  );

  testWidgets('SQLite na Androidzie — $phase, osobny plik testowy', (
    tester,
  ) async {
    if (appFlavor != 'integration') {
      throw StateError(
        'Test wymaga --flavor integration. Nie otwarto żadnej bazy.',
      );
    }
    if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(run)) {
      throw ArgumentError('Niepoprawny identyfikator testu.');
    }
    if (phase != 'create' && phase != 'verify') {
      throw ArgumentError('Niepoprawna faza testu.');
    }
    final databasePath = path.join(
      await getDatabasesPath(),
      'fueltrack_test_3b_$run.db',
    );
    final database = AppDatabase(databasePath: databasePath);
    final repository = RefuelingRepository(database);
    final controller = _Controller(repository);
    try {
      await controller.load();
      expect(controller.error, isNull);
      if (phase == 'create') {
        expect(controller.entries, isEmpty);
      } else {
        expect(controller.entries, hasLength(1));
      }
      await tester.pumpWidget(FuelTrackApp(controller: controller));
      await tester.pumpAndSettle();

      if (phase == 'create') {
        final add = find.widgetWithText(FilledButton, 'Dodaj tankowanie');
        await tester.ensureVisible(add);
        await tester.tap(add);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(const ValueKey('fuel-type')));
        await tester.tap(find.byKey(const ValueKey('fuel-type')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Diesel').last);
        await tester.pumpAndSettle();
        for (final item in {
          'odometer': '125000',
          'liters': '42.501',
          'price-per-liter': '6,49',
          'station': 'Test integracyjny 3B',
          'note': 'Osobna baza testowa',
        }.entries) {
          await tester.ensureVisible(field(item.key));
          await tester.enterText(field(item.key), item.value);
          await tester.pumpAndSettle();
        }
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byType(SwitchListTile));
        await tester.tap(find.byType(SwitchListTile));
        await tester.pumpAndSettle();
        final save = find.widgetWithText(FilledButton, 'Zapisz tankowanie');
        await tester.ensureVisible(save);
        await tester.pumpAndSettle();
        await tester.tap(save);
        await controller.pendingSave;
        await tester.pumpAndSettle();
      }

      expect(find.text('Test integracyjny 3B'), findsOneWidget);
      expect(find.text('Jeszcze bez tankowań'), findsNothing);
      final saved = (await repository.getAll()).single;
      expect(saved.volumeMl, 42501);
      expect(saved.pricePerLiterGrosz, 649);
      expect(saved.odometerKm, 125000);
      expect(saved.fuelType, FuelType.diesel);
      expect(saved.fullTank, isTrue);
      expect(saved.note, 'Osobna baza testowa');
      expect(saved.latitude, isNull);
      expect(saved.longitude, isNull);
      await tester.tap(find.text('Historia'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(RefuelingHistoryCard));
      await tester.pumpAndSettle();
      expect(find.text('Szczegóły tankowania'), findsOneWidget);
      expect(find.text('42,501 l'), findsOneWidget);
      expect(find.text('6,49 zł/l'), findsOneWidget);
      expect(find.text('275,83 zł'), findsOneWidget);
      for (final action in ['Edytuj', 'Usuń']) {
        expect(
          tester
              .widget<OutlinedButton>(
                find.widgetWithText(OutlinedButton, action),
              )
              .onPressed,
          isNotNull,
        );
      }
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      await database.close();
      // Nigdy nie dotyka fueltrack.db; usuwa tylko plik tego konkretnego testu.
      if (phase == 'verify' &&
          path.basename(databasePath) == 'fueltrack_test_3b_$run.db') {
        await deleteDatabase(databasePath);
      }
    }
  });
}
