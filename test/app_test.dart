import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fueltrack/app.dart';

void main() {
  testWidgets('Uruchamia ekran startowy z polską lokalizacją', (tester) async {
    await tester.pumpWidget(const FuelTrackApp());
    await tester.pumpAndSettle();

    expect(find.text('FuelTrack'), findsOneWidget);
    expect(find.text('Dziennik tankowań'), findsOneWidget);
    final context = tester.element(find.byType(Scaffold));
    expect(Localizations.localeOf(context), const Locale('pl', 'PL'));
    expect(MaterialLocalizations.of(context).backButtonTooltip, 'Wstecz');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Obsługuje mały ekran i powiększony tekst', (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(const FuelTrackApp());
    await tester.pumpAndSettle();

    expect(find.text('Dziennik tankowań'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
