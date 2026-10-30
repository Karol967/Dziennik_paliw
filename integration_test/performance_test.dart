import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';
import 'package:fueltrack/app.dart';
import 'package:fueltrack/data/app_database.dart';
import 'package:fueltrack/data/refueling_repository.dart';
import 'package:fueltrack/logic/fuel_statistics.dart';
import 'package:fueltrack/ui/controllers/refueling_controller.dart';
import 'package:fueltrack/ui/widgets/refueling_history_card.dart';

import '../test/support/performance_records.dart';
import 'support/memory_probe.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const run = String.fromEnvironment('FUELTRACK_TEST_RUN');
  const phase = String.fromEnvironment(
    'FUELTRACK_BENCHMARK',
    defaultValue: 'after',
  );
  testWidgets('Izolowany pomiar pamięci i wydajności $phase', (tester) async {
    if (appFlavor != 'integration' ||
        !RegExp(r'^[0-9]{10,20}$').hasMatch(run) ||
        !['before', 'after'].contains(phase)) {
      throw StateError(
        'Pomiar wymaga --flavor integration i poprawnych parametrów.',
      );
    }
    binding.reportData ??= <String, dynamic>{};
    final report = binding.reportData!;
    report['environment'] = {
      'phase': phase,
      'mode': kProfileMode
          ? 'profile'
          : kDebugMode
          ? 'debug'
          : 'release',
      'dart': Platform.version,
      'platform': Platform.operatingSystem,
      'run': run,
    };
    MemoryProbe? probe;
    try {
      probe = await MemoryProbe.connect();
    } catch (error) {
      report['memory_unavailable'] = error.toString();
    }
    try {
      for (final count in [100, 1000, 5000]) {
        final filename = 'fueltrack_test_6_${run}_${phase}_$count.db';
        final databasePath = path.join(await getDatabasesPath(), filename);
        final database = AppDatabase(databasePath: databasePath);
        final repository = RefuelingRepository(database);
        final controller = RefuelingController(repository);
        try {
          final records = performanceRecords(count);
          final db = await database.database;
          final batch = db.batch();
          for (final record in records) {
            batch.insert('refuelings', record.toMap());
          }
          await batch.commit(noResult: true);
          final readTimes = <int>[], calculationTimes = <int>[];
          for (var repeat = 0; repeat < 6; repeat++) {
            final watch = Stopwatch()..start();
            final loaded = await repository.getAll();
            watch.stop();
            expect(loaded.length, count);
            if (repeat > 0) readTimes.add(watch.elapsedMicroseconds);
            watch.reset();
            watch.start();
            final stats = FuelStatistics(loaded);
            watch.stop();
            expect(stats.totals.count, count);
            if (repeat > 0) calculationTimes.add(watch.elapsedMicroseconds);
          }
          await controller.load();
          await tester.pumpWidget(FuelTrackApp(controller: controller));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Historia'));
          await tester.pumpAndSettle();
          final cards = find
              .byType(RefuelingHistoryCard, skipOffstage: false)
              .evaluate()
              .length;
          final sample = <String, Object?>{
            'read_us': readTimes,
            'read_ms_median': median(readTimes),
            'statistics_us': calculationTimes,
            'statistics_ms_median': median(calculationTimes),
            'history_cards': cards,
          };
          if (probe != null) sample['memory_initial'] = await probe.sample();
          final watch = Stopwatch()..start();
          await binding.watchPerformance(() async {
            for (var repeat = 0; repeat < 5; repeat++) {
              await tester.tap(find.text('Statystyki'));
              await tester.pumpAndSettle();
              await tester.tap(find.text('Pulpit'));
              await tester.pumpAndSettle();
              await tester.tap(find.text('Historia'));
              await tester.pumpAndSettle();
            }
          }, reportKey: 'tabs_$count');
          watch.stop();
          sample['15_tab_switches_with_observer_ms'] =
              watch.elapsedMicroseconds / 1000;
          final scrollable = find.descendant(
            of: find.byKey(const PageStorageKey('history')),
            matching: find.byType(Scrollable),
          );
          await binding.watchPerformance(() async {
            for (var repeat = 0; repeat < 8; repeat++) {
              await tester.fling(scrollable, const Offset(0, -1000), 1500);
              await tester.pumpAndSettle();
            }
          }, reportKey: 'scroll_$count');
          if (count == 5000) {
            await tester.tap(find.text('Pulpit'));
            await tester.pumpAndSettle();
            if (probe != null) {
              sample['memory_before_forms'] = await probe.sample();
            }
            final formMemory = <Object?>[];
            for (var repeat = 0; repeat < 30; repeat++) {
              final add = find.widgetWithText(FilledButton, 'Dodaj tankowanie');
              await tester.ensureVisible(add);
              await tester.tap(add);
              await tester.pumpAndSettle();
              await tester.tap(find.byTooltip('Wstecz'));
              await tester.pumpAndSettle();
              if (probe != null && (repeat + 1) % 10 == 0) {
                formMemory.add(await probe.sample());
              }
            }
            sample['memory_after_forms_10_20_30'] = formMemory;
            // Obrót dotyczy wyłącznie aktywności pakietu testowego.
            try {
              await SystemChrome.setPreferredOrientations([
                DeviceOrientation.landscapeLeft,
              ]);
              await tester.pumpAndSettle();
              await tester.tap(find.text('Historia'));
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
            } finally {
              await SystemChrome.setPreferredOrientations([]);
              await tester.pumpAndSettle();
            }
          }
          report['dataset_$count'] = sample;
          expect(tester.takeException(), isNull);
        } finally {
          await tester.pumpWidget(const SizedBox.shrink());
          controller.dispose();
          await database.close();
          if (path.basename(databasePath) == filename) {
            await deleteDatabase(databasePath);
          }
        }
      }
    } finally {
      await probe?.close();
    }
  });
}
