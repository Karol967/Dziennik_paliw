import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fueltrack/data/app_database.dart';
import 'package:fueltrack/logic/exact_ratio.dart';
import 'package:fueltrack/logic/fuel_statistics.dart';
import 'package:fueltrack/models/fuel_type.dart';
import 'package:fueltrack/models/refueling.dart';
import 'package:fueltrack/ui/screens/refueling_form_screen.dart';
import 'package:fueltrack/ui/view_data/statistics_presentation.dart';
import 'package:fueltrack/ui/widgets/summary_metric_card.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'history_statistics_test.dart' show pumpScreen;
import 'refueling_flow_test.dart' as flow;
import 'refueling_crud_flow_test.dart' as crud;

DateTime get base =>
    DateTime.utc(DateTime.now().year, DateTime.now().month - 1, 10, 12);
Refueling sample(
  int day,
  int odo,
  int ml,
  int price, {
  bool full = true,
  FuelType fuel = FuelType.petrol,
}) => Refueling(
  refueledAtUtc: base.add(Duration(days: day)),
  utcOffsetMinutes: 0,
  odometerKm: odo,
  volumeMl: ml,
  pricePerLiterGrosz: price,
  fullTank: full,
  fuelType: fuel,
  stationName: 'Stacja $day',
);

String? metric(WidgetTester tester, String key) =>
    tester.widget<SummaryMetricCard>(find.byKey(ValueKey(key))).value;
Finder scopedText(String key, String text) => find.descendant(
  of: find.byKey(ValueKey(key)),
  matching: find.text(text, findRichText: true),
);

Future<void> month(WidgetTester tester, DateTime selected) async {
  final button = find.byKey(const ValueKey('statistics-month'));
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
  final now = DateTime.now();
  for (var i = now.year; i > selected.year; i--) {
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
  await tester.ensureVisible(find.text(names[selected.month - 1]));
  await tester.tap(find.text(names[selected.month - 1]));
  await tester.tap(find.widgetWithText(FilledButton, 'Wybierz'));
  await tester.pumpAndSettle();
}

Future<void> selectFuel(
  WidgetTester tester,
  FuelType current,
  FuelType selected,
) async {
  final selector = find.byKey(ValueKey('statistics-fuel-${current.code}'));
  await tester.ensureVisible(selector);
  await tester.tap(selector);
  await tester.pumpAndSettle();
  await tester.tap(find.text(fuelLabel(selected)).last);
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
  Future<void> seed(
    WidgetTester tester,
    flow.Scenario scenario,
    List<Refueling> entries,
  ) async {
    await tester.runAsync(() async {
      for (final entry in entries) {
        await scenario.repository.create(entry);
      }
    });
  }

  test('Polskie formatowanie zachowuje grosze, duże sumy, precyzję i prawdziwe zero', () {
    expect(PolishNumbers.money(BigInt.from(27583)), '275,83');
    expect(
      PolishNumbers.money(BigInt.parse('123456789012345678901')),
      '1 234 567 890 123 456 789,01',
    );
    expect(PolishNumbers.money(BigInt.zero), '0,00');
    expect(PolishNumbers.decimal(BigInt.one, 3), '0,001');
    expect(PolishNumbers.consumption(null), isNull);
    expect(
      PolishNumbers.estimatedMoney(ExactRatio(BigInt.zero, BigInt.one)),
      '≈ 0,00',
    );
  });

  test('Podgląd używa tego samego kosztu, a wybór paliwa zachowuje mieszane odcinki', () {
    expect(
      FuelStatistics.costGroszForUnits(
        volumeMl: 42501,
        pricePerLiterGrosz: 649,
      ),
      BigInt.from(27583),
    );
    expect(
      () => FuelStatistics.costGroszForUnits(
        volumeMl: 0,
        pricePerLiterGrosz: 649,
      ),
      throwsArgumentError,
    );
    final stats = FuelStatistics([
      sample(0, 10000, 45000, 600),
      sample(1, 10200, 10000, 300, full: false, fuel: FuelType.lpg),
      sample(2, 10500, 30000, 600),
    ]);
    expect(
      stats.measurementForFuel(FuelType.petrol).consumptionLitersPer100Km,
      isNull,
    );
    expect(
      identical(
        stats.monthlyTotals(year: base.year, month: base.month),
        stats.monthlyTotals(year: base.year, month: base.month),
      ),
      isTrue,
    );
    expect(
      identical(
        stats.measurementForFuel(FuelType.petrol),
        stats.measurementForFuel(FuelType.petrol),
      ),
      isTrue,
    );
  });

  testWidgets(
    'Koszt formularza reaguje na przecinek, kropkę, niepełne dane i edycję',
    (tester) async {
      await pumpScreen(tester, const RefuelingFormScreen());
      expect(scopedText('form-total-cost', '— zł'), findsOneWidget);
      await crud.editField(tester, 'liters', '42.501');
      await crud.editField(tester, 'price-per-liter', '6,49');
      expect(scopedText('form-total-cost', '275,83 zł'), findsOneWidget);
      await crud.editField(tester, 'liters', '1,0001');
      expect(scopedText('form-total-cost', '— zł'), findsOneWidget);
      await crud.editField(tester, 'liters', '0,001');
      await crud.editField(tester, 'price-per-liter', '5');
      expect(scopedText('form-total-cost', '0,01 zł'), findsOneWidget);
      await crud.editField(tester, 'price-per-liter', '4,99');
      expect(scopedText('form-total-cost', '0,00 zł'), findsOneWidget);
      await crud.editField(tester, 'price-per-liter', '');
      expect(scopedText('form-total-cost', '— zł'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpScreen(
        tester,
        RefuelingFormScreen(initialEntry: sample(0, 10000, 42501, 649)),
      );
      expect(scopedText('form-total-cost', '275,83 zł'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Pulpit pokazuje rzeczywisty miesiąc i koszt ostatniego tankowania',
    (tester) async {
      final scenario = memory();
      final now = DateTime.now();
      await seed(tester, scenario, [
        Refueling(
          refueledAtUtc: now.toUtc(),
          utcOffsetMinutes: now.timeZoneOffset.inMinutes,
          odometerKm: 10000,
          volumeMl: 42501,
          pricePerLiterGrosz: 649,
          fuelType: FuelType.petrol,
          fullTank: true,
        ),
      ]);
      await scenario.mount(tester);
      expect(
        scopedText('dashboard-month-spending', '275,83 zł'),
        findsOneWidget,
      );
      expect(metric(tester, 'dashboard-consumption'), isNull);
      expect(metric(tester, 'dashboard-cost-100'), isNull);
      await crud.openDetails(tester);
      expect(find.text('275,83 zł'), findsOneWidget);
    },
  );

  testWidgets('Sumy ogólne, cena ważona i wybór miesiąca korzystają z SQLite', (
    tester,
  ) async {
    final scenario = memory();
    await seed(tester, scenario, [
      sample(0, 10000, 40000, 600),
      sample(1, 10500, 10000, 800),
    ]);
    await scenario.mount(tester);
    final statistics = scenario.controller.statistics;
    await tester.tap(find.text('Statystyki'));
    await tester.pumpAndSettle();
    expect(
      scopedText('statistics-total-spending', '320,00 zł'),
      findsOneWidget,
    );
    expect(metric(tester, 'statistics-total-volume'), '50,000');
    expect(metric(tester, 'statistics-total-count'), '2');
    expect(metric(tester, 'statistics-weighted-price'), '6,40');
    expect(metric(tester, 'statistics-month-spending'), '0,00');
    expect(metric(tester, 'statistics-month-count'), '0');
    await month(tester, base);
    expect(metric(tester, 'statistics-month-spending'), '320,00');
    expect(metric(tester, 'statistics-month-count'), '2');
    expect(metric(tester, 'statistics-month-volume'), '50,000');
    expect(identical(statistics, scenario.controller.statistics), isTrue);
    expect(scenario.repository.reads, 1);
  });

  testWidgets(
    'Pełne i częściowe tankowania dają zgodne spalanie i szacunek kosztu na obu ekranach',
    (tester) async {
      final scenario = memory();
      await seed(tester, scenario, [
        sample(0, 10000, 45000, 600),
        sample(1, 10200, 15000, 600, full: false),
        sample(2, 10500, 25000, 700),
      ]);
      await scenario.mount(tester);
      expect(metric(tester, 'dashboard-consumption'), '8,00');
      expect(metric(tester, 'dashboard-cost-100'), '≈ 53,00');
      await tester.tap(find.text('Statystyki'));
      await tester.pumpAndSettle();
      expect(metric(tester, 'statistics-consumption'), '8,00');
      expect(metric(tester, 'statistics-cost-100'), '≈ 53,00');
      expect(
        find.textContaining('Koszt 100 km jest szacunkowy'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Wybór paliwa nie łączy spalania ani nie zmienia ogólnych sum zakupów',
    (tester) async {
      final scenario = memory();
      await seed(tester, scenario, [
        sample(0, 10000, 45000, 600),
        sample(1, 10500, 40000, 600),
        sample(2, 11000, 45000, 300, fuel: FuelType.lpg),
        sample(3, 11500, 30000, 300, fuel: FuelType.lpg),
      ]);
      await scenario.mount(tester);
      expect(metric(tester, 'dashboard-consumption'), isNull);
      expect(metric(tester, 'dashboard-cost-100'), '≈ 33,00');
      await tester.tap(find.text('Statystyki'));
      await tester.pumpAndSettle();
      expect(
        metric(tester, 'statistics-consumption'),
        '6,00',
      ); // Najnowsze paliwo.
      final spending = scenario.controller.statistics.totals.spentGrosz;
      await selectFuel(tester, FuelType.lpg, FuelType.petrol);
      expect(metric(tester, 'statistics-consumption'), '8,00');
      expect(metric(tester, 'statistics-cost-100'), '≈ 48,00');
      await selectFuel(tester, FuelType.petrol, FuelType.diesel);
      expect(metric(tester, 'statistics-consumption'), isNull);
      expect(metric(tester, 'statistics-cost-100'), isNull);
      expect(
        scopedText(
          'statistics-total-spending',
          '${PolishNumbers.money(spending)} zł',
        ),
        findsOneWidget,
      );
      expect(scenario.repository.reads, 1);
    },
  );

  for (final entries in [
    <Refueling>[],
    [sample(0, 10000, 20000, 600, full: false)],
    [
      sample(0, 10000, 20000, 600, full: false),
      sample(1, 10100, 10000, 600, full: false),
    ],
    [sample(0, 10000, 20000, 600), sample(1, 10100, 10000, 600, full: false)],
  ]) {
    testWidgets(
      'Niewystarczające dane: ${entries.length} wpisów / ${entries.where((e) => e.fullTank).length} pełnych',
      (tester) async {
        final scenario = memory();
        await seed(tester, scenario, entries);
        await scenario.mount(tester);
        expect(metric(tester, 'dashboard-consumption'), isNull);
        expect(metric(tester, 'dashboard-cost-100'), isNull);
        await tester.tap(find.text('Statystyki'));
        await tester.pumpAndSettle();
        expect(metric(tester, 'statistics-consumption'), isNull);
        expect(metric(tester, 'statistics-cost-100'), isNull);
        expect(
          metric(tester, 'statistics-total-count'),
          entries.length.toString(),
        );
      },
    );
  }

  testWidgets(
    'Edycja, usunięcie granicy i nowy zapis odświeżają wszystkie wyniki bez ponownego odczytu',
    (tester) async {
      final scenario = memory();
      await seed(tester, scenario, [
        sample(0, 10000, 40000, 600),
        sample(1, 10500, 40000, 600),
      ]);
      await scenario.mount(tester);
      final oldStatistics = scenario.controller.statistics;
      await crud.openDetails(tester);
      await crud.tapAction(tester, 'Edytuj');
      await crud.editField(tester, 'liters', '30');
      await crud.saveEdit(tester, scenario);
      expect(find.text('180,00 zł'), findsOneWidget);
      expect(identical(oldStatistics, scenario.controller.statistics), isFalse);
      await tester.tap(find.byTooltip('Wstecz'));
      await tester.pumpAndSettle();
      expect(find.text('180,00 zł'), findsOneWidget); // Historia.
      await tester.tap(find.text('Pulpit'));
      await tester.pumpAndSettle();
      expect(metric(tester, 'dashboard-consumption'), '6,00');
      await tester.tap(find.text('Statystyki'));
      await tester.pumpAndSettle();
      expect(
        scopedText('statistics-total-spending', '420,00 zł'),
        findsOneWidget,
      );
      await crud.openDetails(tester);
      await crud.confirmDelete(tester, scenario);
      await tester.tap(find.text('Statystyki'));
      await tester.pumpAndSettle();
      expect(metric(tester, 'statistics-consumption'), isNull);
      expect(
        scopedText('statistics-total-spending', '240,00 zł'),
        findsOneWidget,
      );
      await tester.tap(find.text('Pulpit'));
      await tester.pumpAndSettle();
      await flow.openForm(tester);
      for (final field in {
        'odometer': '11000',
        'liters': '20',
        'price-per-liter': '7',
      }.entries) {
        await crud.editField(tester, field.key, field.value);
      }
      await tester.ensureVisible(find.byType(SwitchListTile));
      await tester.tap(find.byType(SwitchListTile));
      expect(scopedText('form-total-cost', '140,00 zł'), findsOneWidget);
      await flow.save(tester, scenario);
      expect(metric(tester, 'dashboard-consumption'), '2,00');
      expect(metric(tester, 'dashboard-cost-100'), '≈ 14,00');
      await tester.tap(find.text('Statystyki'));
      await tester.pumpAndSettle();
      expect(
        scopedText('statistics-total-spending', '380,00 zł'),
        findsOneWidget,
      );
      expect(metric(tester, 'statistics-month-spending'), '140,00');
      expect(scenario.repository.reads, 1);
    },
  );

  testWidgets(
    'Statystyki i wpisy przetrwają nową instancję aplikacji i bazy plikowej',
    (tester) async {
      final directory = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('fueltrack_stats_'),
      ))!;
      final filename = '${directory.path}/test.db';
      addTearDown(
        () => tester.runAsync(() => directory.delete(recursive: true)),
      );
      final first = flow.Scenario(
        AppDatabase(factory: databaseFactoryFfi, databasePath: filename),
      );
      await seed(tester, first, [
        sample(0, 10000, 45000, 600),
        sample(1, 10500, 40000, 600),
      ]);
      await first.mount(tester);
      final id = first.controller.entries.first.id!;
      await tester.runAsync(
        () => first.controller.update(
          Refueling.fromMap({
            ...first.controller.entries.first.toMap(),
            'volume_ml': 30000,
          }),
        ),
      );
      expect(first.controller.entries.first.id, id);
      await first.dispose(tester);
      final second = flow.Scenario(
        AppDatabase(factory: databaseFactoryFfi, databasePath: filename),
      );
      await second.mount(tester);
      expect(metric(tester, 'dashboard-consumption'), '6,00');
      await tester.tap(find.text('Statystyki'));
      await tester.pumpAndSettle();
      expect(
        scopedText('statistics-total-spending', '450,00 zł'),
        findsOneWidget,
      );
      expect(metric(tester, 'statistics-total-count'), '2');
    },
  );

  for (final size in [
    const Size(320, 480),
    const Size(640, 320),
    const Size(1024, 800),
  ]) {
    testWidgets('Rzeczywiste wyniki pozostają czytelne: $size, duża czcionka', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      });
      final scenario = memory();
      await seed(tester, scenario, [
        sample(0, 10000, 1234567, 649),
        sample(1, 10500, 1234567, 649),
      ]);
      await scenario.mount(tester);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Statystyki'));
      await tester.pumpAndSettle();
      expect(metric(tester, 'statistics-total-volume'), '2 469,134');
      expect(tester.takeException(), isNull);
      await selectFuel(tester, FuelType.petrol, FuelType.lpg);
      expect(metric(tester, 'statistics-consumption'), isNull);
      expect(tester.takeException(), isNull);
    });
  }
}
