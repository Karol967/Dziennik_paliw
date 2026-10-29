import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fueltrack/app.dart';
import 'package:fueltrack/data/app_database.dart';
import 'package:fueltrack/data/refueling_repository.dart';
import 'package:fueltrack/ui/controllers/refueling_controller.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> pumpFuelTrackApp(WidgetTester tester) async {
  sqfliteFfiInit();
  final database = AppDatabase(
    factory: databaseFactoryFfi,
    databasePath: inMemoryDatabasePath,
  );
  final controller = RefuelingController(RefuelingRepository(database));
  await tester.runAsync(controller.load);
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
    await tester.runAsync(database.close);
  });
  await tester.pumpWidget(FuelTrackApp(controller: controller));
  await tester.pumpAndSettle();
}
