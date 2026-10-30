import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fueltrack/app.dart';
import 'package:fueltrack/data/app_database.dart';
import 'package:fueltrack/data/refueling_repository.dart';
import 'package:fueltrack/logic/fuel_statistics.dart';
import 'package:fueltrack/ui/controllers/refueling_controller.dart';
import 'package:fueltrack/ui/widgets/refueling_history_card.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/performance_records.dart';

void main() {
  setUpAll(sqfliteFfiInit);
  const phase = String.fromEnvironment('FUELTRACK_BENCHMARK');
  final results = <String, Object?>{};
  Future<List<int>> measure(Future<void> Function() action) async {
    await action(); // rozgrzewka, nie wchodzi do mediany
    final samples = <int>[];
    for (var i = 0; i < 5; i++) {
      final watch = Stopwatch()..start();
      await action();
      watch.stop();
      samples.add(watch.elapsedMicroseconds);
    }
    return samples;
  }

  tearDownAll(() async {
    if (phase.isNotEmpty) {
      if (!['before', 'after'].contains(phase)) {
        throw ArgumentError('Faza pomiaru.');
      }
      await File('.dart_tool/stage6-$phase-host.json').writeAsString(
        const JsonEncoder.withIndent('  ').convert({
          'platform': Platform.operatingSystem,
          'dart': Platform.version,
          'phase': phase,
          'samples': results,
        }),
      );
    }
  });
  for (final count in [100, 1000, 5000]) {
    testWidgets('SQLite i leniwa historia: $count wpisów', (tester) async {
      final database = AppDatabase(
        factory: databaseFactoryFfi,
        databasePath: inMemoryDatabasePath,
      );
      final repository = RefuelingRepository(database);
      final records = performanceRecords(count);
      final db = (await tester.runAsync(() => database.database))!;
      final batch = db.batch();
      for (final record in records) {
        batch.insert('refuelings', record.toMap());
      }
      await tester.runAsync(() => batch.commit(noResult: true));
      final plan = (await tester.runAsync(
        () => db.rawQuery(
          'EXPLAIN QUERY PLAN SELECT * FROM refuelings ORDER BY refueled_at_utc_ms DESC, id DESC',
        ),
      ))!;
      expect(plan.toString(), contains('idx_refuelings_date'));
      expect(plan.toString(), isNot(contains('TEMP B-TREE')));
      final reads = (await tester.runAsync(
        () => measure(() async {
          expect((await repository.getAll()).length, count);
        }),
      ))!;
      final statistics = (await tester.runAsync(
        () => measure(() async {
          expect(FuelStatistics(records).totals.count, count);
        }),
      ))!;
      final controller = RefuelingController(repository);
      try {
        await tester.runAsync(controller.load);
        await tester.pumpWidget(FuelTrackApp(controller: controller));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Historia'));
        await tester.pumpAndSettle();
        final cards = find
            .byType(RefuelingHistoryCard, skipOffstage: false)
            .evaluate()
            .length;
        expect(cards, lessThan(count));
        if (phase != 'before') {
          expect(
            cards,
            lessThan(20),
            reason: 'Budujemy tylko widoczny fragment, nie pierwszą kartę każdego miesiąca.',
          );
        }
        final snapshot = controller.statistics;
        final tabs = Stopwatch()..start();
        for (var i = 0; i < 5; i++) {
          await tester.tap(find.text('Statystyki'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Pulpit'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Historia'));
          await tester.pumpAndSettle();
        }
        tabs.stop();
        expect(identical(snapshot, controller.statistics), isTrue);
        results['$count'] = {
          'read_ms_median': median(reads),
          'read_us': reads,
          'statistics_ms_median': median(statistics),
          'statistics_us': statistics,
          'history_cards': cards,
          '15_tab_switches_ms': tabs.elapsedMicroseconds / 1000,
          'query_plan': plan,
        };
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        controller.dispose();
        await tester.runAsync(database.close);
      }
    });
  }
}
