import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fueltrack/app.dart';

void main() {
  testWidgets('Pokazuje polski pulpit bez fikcyjnych tankowań', (tester) async {
    await tester.pumpWidget(const FuelTrackApp());
    await tester.pumpAndSettle();

    expect(find.text('FuelTrack'), findsOneWidget);
    expect(find.text('0,00 zł', findRichText: true), findsOneWidget);
    expect(find.text('—'), findsNWidgets(2));
    expect(find.text('Brak tankowań w tym miesiącu'), findsOneWidget);
    expect(find.text('Jeszcze bez tankowań'), findsOneWidget);
    final context = tester.element(find.byType(Scaffold));
    expect(Localizations.localeOf(context), const Locale('pl', 'PL'));
    expect(MaterialLocalizations.of(context).backButtonTooltip, 'Wstecz');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Przełącza zakładki i wraca przyciskiem systemowym na pulpit', (
    tester,
  ) async {
    await tester.pumpWidget(const FuelTrackApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Historia'));
    await tester.pumpAndSettle();
    expect(find.text('Historia tankowań'), findsOneWidget);

    await tester.tap(find.text('Statystyki'));
    await tester.pumpAndSettle();
    expect(find.text('Statystyki paliwa'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Wydatki na paliwo'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Otwiera osobny widok dodawania i pozwala wrócić', (
    tester,
  ) async {
    await tester.pumpWidget(const FuelTrackApp());
    await tester.pumpAndSettle();
    final addButton = find.widgetWithText(FilledButton, 'Dodaj tankowanie');
    await tester.ensureVisible(addButton);
    await tester.tap(addButton);
    await tester.pumpAndSettle();

    expect(find.text('Dane tankowania'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(TextFormField), findsNWidgets(5));

    await tester.tap(find.byTooltip('Wstecz'));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Jeszcze bez tankowań'), findsOneWidget);
  });

  testWidgets('Odnośnik historii działa i zachowuje przewinięcie pulpitu', (
    tester,
  ) async {
    await tester.pumpWidget(const FuelTrackApp());
    await tester.pumpAndSettle();
    final historyLink = find.text('Zobacz historię');
    await tester.ensureVisible(historyLink);
    final scrollable = tester.state<ScrollableState>(
      find.descendant(
        of: find.byKey(const PageStorageKey('dashboard')),
        matching: find.byType(Scrollable),
      ),
    );
    final offset = scrollable.position.pixels;

    await tester.tap(historyLink);
    await tester.pumpAndSettle();
    expect(find.text('Historia tankowań'), findsOneWidget);
    await tester.tap(find.text('Pulpit'));
    await tester.pumpAndSettle();
    expect(scrollable.position.pixels, offset);
  });

  for (final layout in [
    (size: const Size(320, 480), scale: 2.0),
    (size: const Size(640, 320), scale: 1.0),
    (size: const Size(1024, 800), scale: 1.0),
  ]) {
    testWidgets('Układ ${layout.size}, skala tekstu ${layout.scale}', (
      tester,
    ) async {
      tester.view.physicalSize = layout.size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = layout.scale;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await tester.pumpWidget(const FuelTrackApp());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final addButton = find.widgetWithText(FilledButton, 'Dodaj tankowanie');
      await tester.ensureVisible(addButton);
      await tester.tap(addButton);
      await tester.pumpAndSettle();
      expect(find.text('Dane tankowania'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Wstecz'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Jeszcze bez tankowań'));
      expect(tester.takeException(), isNull);
      for (final tab in ['Historia', 'Statystyki', 'Pulpit']) {
        await tester.tap(find.text(tab).last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });
  }
}
