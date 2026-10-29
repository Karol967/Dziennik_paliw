import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:fueltrack/app.dart';
import 'package:fueltrack/data/app_database.dart';
import 'package:fueltrack/data/refueling_repository.dart';
import 'package:fueltrack/models/refueling.dart';
import 'package:fueltrack/ui/controllers/refueling_controller.dart';
import 'package:fueltrack/ui/widgets/refueling_history_card.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

class TrackingController extends RefuelingController {
  TrackingController(super.repository);
  Future<void>? pending;
  @override
  Future<void> add(Refueling entry) => pending = super.add(entry);
  @override
  Future<void> update(Refueling entry) => pending = super.update(entry);
  @override
  Future<void> delete(int id) => pending = super.delete(id);
}

Finder field(String key) => find.descendant(
  of: find.byKey(ValueKey(key)),
  matching: find.byType(TextField),
);

Future<void> enter(WidgetTester tester, String key, String text) async {
  await tester.ensureVisible(field(key));
  await tester.enterText(field(key), text);
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  expect(
    tester.widget<TextField>(field(key)).controller!.text,
    ['liters', 'price-per-liter'].contains(key)
        ? text.replaceAll('.', ',')
        : text,
  );
}

Future<void> action(WidgetTester tester, String label) async {
  final button = find.widgetWithText(OutlinedButton, label);
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

Future<void> submit(
  WidgetTester tester,
  TrackingController controller,
  String label,
) async {
  final button = find.widgetWithText(FilledButton, label);
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  final previous = controller.pending;
  await tester.tap(button);
  await tester.pumpAndSettle();
  expect(
    identical(controller.pending, previous),
    isFalse,
    reason: 'Przycisk musi rozpocząć nową operację $label',
  );
  await controller.pending;
  await tester.pumpAndSettle();
}

Future<void> remove(WidgetTester tester, TrackingController controller) async {
  await action(tester, 'Usuń');
  await tester.tap(find.widgetWithText(FilledButton, 'Usuń'));
  await tester.pumpAndSettle();
  await controller.pending;
  await tester.pumpAndSettle();
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // Kontrolowane wprowadzanie tekstu; natywne SQLite i nawigacja pozostają aktywne.
  binding.testTextInput.register();
  const phase = String.fromEnvironment(
    'FUELTRACK_TEST_PHASE',
    defaultValue: 'create',
  );
  const run = String.fromEnvironment('FUELTRACK_TEST_RUN');
  testWidgets('Izolowany Android: CRUD i restart — $phase', (tester) async {
    // Sprawdzenie przed otwarciem jakiegokolwiek pliku SQLite.
    if (appFlavor != 'integration') {
      throw StateError(
        'Wymagany --flavor integration, z osobnym pakietem Androida.',
      );
    }
    if (!RegExp(r'^[0-9]{10,20}$').hasMatch(run) ||
        !['create', 'verify', 'empty'].contains(phase)) {
      throw ArgumentError(
        'Wymagany unikalny FUELTRACK_TEST_RUN i poprawna faza.',
      );
    }
    final filename = 'fueltrack_test_3c_$run.db';
    final databasePath = path.join(await getDatabasesPath(), filename);
    final database = AppDatabase(databasePath: databasePath);
    final repository = RefuelingRepository(database);
    final controller = TrackingController(repository);
    try {
      await controller.load();
      expect(controller.error, isNull);
      await tester.pumpWidget(FuelTrackApp(controller: controller));
      await tester.pumpAndSettle();
      if (phase == 'create') {
        expect(controller.entries, isEmpty);
        for (final station in ['Test 3C pozostaje', 'Test 3C do usunięcia']) {
          final add = find.widgetWithText(FilledButton, 'Dodaj tankowanie');
          await tester.ensureVisible(add);
          await tester.tap(add);
          await tester.pumpAndSettle();
          await enter(tester, 'odometer', '125000');
          await enter(tester, 'liters', '42.501');
          await enter(tester, 'price-per-liter', '6,49');
          await enter(tester, 'station', station);
          await submit(tester, controller, 'Zapisz tankowanie');
        }
        expect(controller.entries, hasLength(2));
        await tester.tap(find.text('Historia'));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(RefuelingHistoryCard).first);
        await tester.pumpAndSettle();
        await action(tester, 'Usuń');
        expect(
          find.textContaining('Test 3C do usunięcia · 42,501 l'),
          findsOneWidget,
        );
        await tester.tap(find.text('Anuluj'));
        await tester.pumpAndSettle();
        expect(controller.entries, hasLength(2));
        await remove(tester, controller);
        expect(controller.entries, hasLength(1));
        final originalId = controller.entries.single.id;
        await tester.tap(find.byType(RefuelingHistoryCard));
        await tester.pumpAndSettle();
        await action(tester, 'Edytuj');
        await enter(tester, 'note', 'Niezapisana zmiana');
        await tester.tap(find.byTooltip('Wstecz'));
        await tester.pumpAndSettle();
        expect(find.text('Niezapisane zmiany'), findsOneWidget);
        await tester.tap(find.text('Kontynuuj edycję'));
        await tester.pumpAndSettle();
        await enter(tester, 'note', 'Zapisana edycja 3C');
        await enter(tester, 'price-per-liter', '7.35');
        await submit(tester, controller, 'Zapisz zmiany');
        expect(controller.entries.single.id, originalId);
        expect(controller.entries.single.note, 'Zapisana edycja 3C');
        expect((await repository.getAll()).single.note, 'Zapisana edycja 3C');
        expect(find.text('Zapisana edycja 3C'), findsOneWidget);
        expect(find.text('7,35 zł/l'), findsOneWidget);
        expect((await repository.getAll()), hasLength(1));
      } else if (phase == 'verify') {
        final stored = controller.entries.single;
        expect(stored.id, 1);
        expect(stored.note, 'Zapisana edycja 3C');
        expect(stored.pricePerLiterGrosz, 735);
        expect(stored.volumeMl, 42501);
        expect(find.text('Test 3C pozostaje'), findsOneWidget);
        await tester.tap(find.text('Historia'));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(RefuelingHistoryCard));
        await tester.pumpAndSettle();
        await remove(tester, controller);
        expect(find.text('Jeszcze bez wpisów'), findsOneWidget);
        await tester.tap(find.text('Pulpit'));
        await tester.pumpAndSettle();
        expect(find.text('Jeszcze bez tankowań'), findsOneWidget);
      } else {
        expect(controller.entries, isEmpty);
        expect(find.text('Jeszcze bez tankowań'), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      await database.close();
      if (phase == 'empty' && path.basename(databasePath) == filename) {
        await deleteDatabase(databasePath);
      }
    }
  });
}
