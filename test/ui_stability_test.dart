import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fueltrack/logic/fuel_statistics.dart';
import 'package:fueltrack/ui/screens/dashboard_screen.dart';
import 'package:fueltrack/ui/screens/history_screen.dart';
import 'package:fueltrack/ui/screens/refueling_details_screen.dart';
import 'package:fueltrack/ui/screens/refueling_form_screen.dart';
import 'package:fueltrack/ui/screens/statistics_screen.dart';
import 'package:fueltrack/ui/view_data/refueling_view_mapper.dart';
import 'package:fueltrack/ui/widgets/refueling_history_card.dart';

import 'fixtures/refueling_records.dart';
import 'support/fake_geocoding_service.dart';
import 'support/fake_location_service.dart';
import 'history_statistics_test.dart' show pumpScreen;
import 'refueling_form_test.dart' show pumpForm;

void main() {
  testWidgets(
    'Leniwa historia zachowuje grupowanie przy różnych przesunięciach strefy',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 2200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final first = refuelingRecord(
        id: 3,
        refueledAtUtc: DateTime.utc(2026, 3, 1),
        utcOffsetMinutes: 840,
      );
      final second = refuelingRecord(
        id: 2,
        refueledAtUtc: DateTime.utc(2026, 2, 28, 23),
        utcOffsetMinutes: -840,
      );
      final third = refuelingRecord(
        id: 1,
        refueledAtUtc: DateTime.utc(2026, 2, 28, 22),
        utcOffsetMinutes: 840,
      );
      final source = [second, third, first];
      await pumpScreen(
        tester,
        HistoryScreen(records: source, onAddRefueling: () {}),
      );
      final ids = tester
          .widgetList<RefuelingHistoryCard>(find.byType(RefuelingHistoryCard))
          .map((card) => card.entry.id)
          .toList();
      expect(ids, [3, 1, 2]);
      expect(source, [second, third, first]);
      expect(find.text('marzec 2026'), findsOneWidget);
      expect(find.text('luty 2026'), findsOneWidget);
    },
  );
  testWidgets(
    'Historia aktualizuje metadane po zmianie migawki i przechodzi do stanu pustego',
    (tester) async {
      final first = refuelingRecord(id: 1, stationName: 'Stara stacja');
      final second = refuelingRecord(id: 2, stationName: 'Nowa stacja');
      await pumpScreen(
        tester,
        HistoryScreen(records: [first], onAddRefueling: () {}),
      );
      expect(find.text('Stara stacja'), findsOneWidget);
      await pumpScreen(
        tester,
        HistoryScreen(records: [second], onAddRefueling: () {}),
      );
      expect(find.text('Nowa stacja'), findsOneWidget);
      expect(find.text('Stara stacja'), findsNothing);
      await pumpScreen(
        tester,
        HistoryScreen(records: const [], onAddRefueling: () {}),
      );
      expect(find.text('Jeszcze bez wpisów'), findsOneWidget);
    },
  );
  for (final size in [
    const Size(320, 480),
    const Size(640, 320),
    const Size(1024, 800),
  ]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('Wszystkie ekrany, długie teksty: $size, czcionka $scale', (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          tester.platformDispatcher.clearTextScaleFactorTestValue();
        });
        final record = refuelingRecord(
          id: 1,
          stationName: 'BardzoDługaNazwaStacjiBezSpacji' * 20,
          note: 'Notatka testowa zawierająca wiele informacji. ' * 100,
          locationAddress: 'Długi ręczny adres, miejscowość i ulica. ' * 10,
        );
        final entry = RefuelingViewMapper.fromModel(record);
        final statistics = FuelStatistics([record]);
        final screens = <Widget>[
          DashboardScreen(
            latestEntry: entry,
            statistics: statistics,
            onAddRefueling: () {},
            onShowHistory: () {},
          ),
          HistoryScreen(records: [record], onAddRefueling: () {}),
          RefuelingDetailsScreen(entry: entry),
          StatisticsScreen(statistics: statistics),
          RefuelingFormScreen(
            key: const ValueKey('stress-create'),
            locationService: FakeLocationService(),
            geocodingService: FakeGeocodingService(),
          ),
          RefuelingFormScreen(
            key: const ValueKey('stress-edit'),
            initialEntry: record,
            locationService: FakeLocationService(),
            geocodingService: FakeGeocodingService(),
          ),
        ];
        for (final screen in screens) {
          await pumpScreen(tester, screen);
          expect(
            tester.takeException(),
            isNull,
            reason: screen.runtimeType.toString(),
          );
        }
      });
    }
  }
  testWidgets('Adres da się edytować na małym ekranie z otwartą klawiaturą', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    await pumpForm(tester);
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    await tester.pumpAndSettle();
    final address = find.byKey(const ValueKey('location-address'));
    await tester.ensureVisible(address);
    await tester.enterText(address, 'Adres przy otwartej klawiaturze');
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(address).controller!.text,
      'Adres przy otwartej klawiaturze',
    );
    expect(find.byTooltip('Ukryj klawiaturę'), findsOneWidget);
    await tester.tap(find.byTooltip('Ukryj klawiaturę'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
