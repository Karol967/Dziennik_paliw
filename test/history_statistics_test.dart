import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fueltrack/app.dart';
import 'package:fueltrack/ui/screens/history_screen.dart';
import 'package:fueltrack/ui/screens/refueling_details_screen.dart';
import 'package:fueltrack/ui/screens/statistics_screen.dart';
import 'package:fueltrack/ui/theme/app_theme.dart';
import 'package:fueltrack/ui/widgets/refueling_history_card.dart';
import 'package:fueltrack/ui/widgets/summary_metric_card.dart';

import 'fixtures/refueling_entries.dart';

Future<void> pumpScreen(WidgetTester tester, Widget screen) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('pl', 'PL'),
      supportedLocales: const [Locale('pl', 'PL')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: AppTheme.light,
      home: Scaffold(body: SafeArea(child: screen)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'Pusta historia otwiera formularz i nie dodaje wpisu po powrocie',
    (tester) async {
      await tester.pumpWidget(const FuelTrackApp());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Historia'));
      await tester.pumpAndSettle();
      expect(find.text('Jeszcze bez wpisów'), findsOneWidget);
      expect(find.byType(RefuelingHistoryCard), findsNothing);
      final addButton = find.widgetWithText(FilledButton, 'Dodaj tankowanie');
      await tester.ensureVisible(addButton);
      await tester.tap(addButton);
      await tester.pumpAndSettle();
      expect(find.text('Dane tankowania'), findsOneWidget);
      await tester.tap(find.byTooltip('Wstecz'));
      await tester.pumpAndSettle();
      expect(find.text('Historia tankowań'), findsOneWidget);
      expect(find.text('Jeszcze bez wpisów'), findsOneWidget);
    },
  );

  testWidgets(
    'Historia sortuje wpisy i grupuje miesiące bez zmiany źródłowej listy',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final source = [previousMonthEntry, olderEntry, newestEntry];
      await pumpScreen(
        tester,
        HistoryScreen(entries: source, onAddRefueling: () {}),
      );
      final cards = tester
          .widgetList<RefuelingHistoryCard>(find.byType(RefuelingHistoryCard))
          .toList();
      expect(cards.map((card) => card.entry), [
        newestEntry,
        olderEntry,
        previousMonthEntry,
      ]);
      expect(source, [previousMonthEntry, olderEntry, newestEntry]);
      expect(find.text('październik 2026'), findsOneWidget);
      expect(find.text('wrzesień 2026'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('październik 2026')).dy,
        lessThan(tester.getTopLeft(find.text('wrzesień 2026')).dy),
      );
      expect(find.text('Diesel'), findsOneWidget);
      expect(find.text('251,10 zł'), findsOneWidget);
      expect(find.text('125 000 km'), findsOneWidget);
      expect(find.text('Benzyna • 40,50 l'), findsOneWidget);
      expect(find.text('Do pełna'), findsOneWidget);
    },
  );

  testWidgets('Karta otwiera szczegóły i pozwala wrócić do listy', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      HistoryScreen(entries: [newestEntry], onAddRefueling: () {}),
    );
    await tester.tap(find.byType(RefuelingHistoryCard));
    await tester.pumpAndSettle();
    expect(find.text('Szczegóły tankowania'), findsOneWidget);
    expect(find.text('251,10 zł'), findsOneWidget);
    await tester.tap(find.byTooltip('Wstecz'));
    await tester.pumpAndSettle();
    expect(find.text('Historia tankowań'), findsOneWidget);
    expect(find.byType(RefuelingHistoryCard), findsOneWidget);
  });

  testWidgets('Szczegóły pokazują komplet informacji i nieaktywne działania', (
    tester,
  ) async {
    await pumpScreen(tester, RefuelingDetailsScreen(entry: newestEntry));
    for (final value in [
      '29.10.2026',
      '13:45',
      '125 000 km',
      'Benzyna',
      '40,50 l',
      '6,20 zł/l',
      '251,10 zł',
      'Tak',
      'Stacja Północna',
      newestEntry.note!,
      newestEntry.address!,
      '52,2297',
      '21,0122',
    ]) {
      expect(find.text(value), findsWidgets);
    }
    for (final action in ['Edytuj', 'Usuń']) {
      expect(
        tester
            .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, action))
            .onPressed,
        isNull,
      );
    }
  });

  testWidgets(
    'Brak opcjonalnych danych nie ukrywa informacji o częściowym tankowaniu',
    (tester) async {
      await pumpScreen(tester, RefuelingDetailsScreen(entry: olderEntry));
      expect(find.text('Nie podano stacji'), findsOneWidget);
      expect(find.text('Brak notatki'), findsOneWidget);
      expect(find.text('Nie dodano adresu'), findsOneWidget);
      expect(find.text('Nie zapisano współrzędnych'), findsNWidgets(2));
      expect(find.text('Nie — tankowanie częściowe'), findsOneWidget);
    },
  );

  testWidgets(
    'Puste statystyki odróżniają zerowe sumy od nieznanego spalania',
    (tester) async {
      await pumpScreen(tester, const StatisticsScreen());
      expect(find.text('Statystyki ogólne'), findsOneWidget);
      expect(find.text('Statystyki miesięczne'), findsOneWidget);
      expect(find.text('Spalanie i koszty'), findsOneWidget);
      expect(find.text('Twój dziennik jest jeszcze pusty.'), findsOneWidget);
      final metrics = tester.widgetList<SummaryMetricCard>(
        find.byType(SummaryMetricCard),
      );
      expect(
        metrics.where((card) => card.value == null).map((card) => card.title),
        ['Średnie spalanie', 'Koszt 100 km'],
      );
      expect(find.text('—'), findsNWidgets(2));
      expect(find.text('0'), findsNWidgets(2));
      expect(
        find.textContaining('Potrzebne są co najmniej dwa pełne tankowania.'),
        findsOneWidget,
      );
    },
  );

  testWidgets('Wybór miesiąca i roku działa, anulowanie zachowuje wybór', (
    tester,
  ) async {
    await pumpScreen(tester, const StatisticsScreen());
    final selector = find.byKey(const ValueKey('statistics-month'));
    await tester.ensureVisible(selector);
    await tester.tap(selector);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Poprzedni rok'));
    await tester.tap(find.text('Luty'));
    await tester.tap(find.widgetWithText(FilledButton, 'Wybierz'));
    await tester.pumpAndSettle();
    final year = DateTime.now().year - 1;
    expect(find.text('luty $year'), findsOneWidget);
    expect(find.text('Brak tankowań w wybranym miesiącu.'), findsOneWidget);
    await tester.tap(selector);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Marzec'));
    await tester.tap(find.text('Anuluj'));
    await tester.pumpAndSettle();
    expect(find.text('luty $year'), findsOneWidget);
  });

  testWidgets('Wybrany miesiąc pozostaje po zmianie zakładki', (tester) async {
    await tester.pumpWidget(const FuelTrackApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Statystyki'));
    await tester.pumpAndSettle();
    final selector = find.byKey(const ValueKey('statistics-month'));
    await tester.ensureVisible(selector);
    await tester.tap(selector);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Luty'));
    await tester.tap(find.widgetWithText(FilledButton, 'Wybierz'));
    await tester.pumpAndSettle();
    final year = DateTime.now().year;
    await tester.tap(find.text('Historia'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Statystyki'));
    await tester.pumpAndSettle();
    expect(find.text('luty $year'), findsOneWidget);
  });

  for (final layout in [
    (size: const Size(320, 480), scale: 2.0),
    (size: const Size(640, 320), scale: 1.0),
  ]) {
    testWidgets(
      'Nowe widoki i wybór miesiąca: ${layout.size}, tekst ${layout.scale}',
      (tester) async {
        tester.view.physicalSize = layout.size;
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = layout.scale;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        await pumpScreen(tester, HistoryScreen(onAddRefueling: () {}));
        await tester.scrollUntilVisible(
          find.widgetWithText(FilledButton, 'Dodaj tankowanie'),
          200,
        );
        expect(tester.takeException(), isNull);
        await pumpScreen(
          tester,
          HistoryScreen(entries: [newestEntry], onAddRefueling: () {}),
        );
        expect(tester.takeException(), isNull);
        await pumpScreen(tester, RefuelingDetailsScreen(entry: newestEntry));
        await tester.ensureVisible(find.text('Usuń'));
        expect(tester.takeException(), isNull);
        await pumpScreen(tester, const StatisticsScreen());
        final selector = find.byKey(const ValueKey('statistics-month'));
        await tester.ensureVisible(selector);
        await tester.tap(selector);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Grudzień'));
        await tester.tap(find.text('Grudzień'));
        await tester.tap(find.widgetWithText(FilledButton, 'Wybierz'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Jak liczymy spalanie?'));
        expect(tester.takeException(), isNull);
      },
    );
  }
}
