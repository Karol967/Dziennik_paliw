import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fueltrack/ui/forms/refueling_form_values.dart';
import 'package:fueltrack/ui/screens/refueling_form_screen.dart';
import 'package:fueltrack/ui/theme/app_theme.dart';
import 'package:fueltrack/ui/widgets/form_picker_button.dart';

Finder field(String name) => find.descendant(
  of: find.byKey(ValueKey(name)),
  matching: find.byType(TextField),
);

Future<void> pumpForm(
  WidgetTester tester, {
  RefuelingFormValues? values,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('pl', 'PL'),
      supportedLocales: const [Locale('pl', 'PL')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: AppTheme.light,
      home: RefuelingFormScreen(initialValues: values),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'Nowy formularz ma bieżącą datę i godzinę, podgląd zapisu i opcjonalny GPS',
    (tester) async {
      final before = DateTime.now();
      await pumpForm(tester);
      final after = DateTime.now();
      final localizations = MaterialLocalizations.of(
        tester.element(find.byType(Scaffold)),
      );
      final date = tester.widget<FormPickerButton>(
        find.byKey(const ValueKey('refueling-date')),
      );
      final time = tester.widget<FormPickerButton>(
        find.byKey(const ValueKey('refueling-time')),
      );
      expect(
        [before, after].map(localizations.formatCompactDate),
        contains(date.value),
      );
      expect(
        [before, after].map(
          (value) => localizations.formatTimeOfDay(
            TimeOfDay.fromDateTime(value),
            alwaysUse24HourFormat: true,
          ),
        ),
        contains(time.value),
      );
      for (final name in [
        'odometer',
        'liters',
        'price-per-liter',
        'station',
        'note',
      ]) {
        expect(tester.widget<TextField>(field(name)).controller!.text, isEmpty);
      }
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isFalse,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Zapisz tankowanie'),
            )
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Pobierz lokalizację'),
            )
            .onPressed,
        isNotNull,
      );
      expect(find.text('— zł'), findsOneWidget);
    },
  );

  testWidgets(
    'Kontrolki paliwa, pełnego baku i polskich liczb zachowują wartości',
    (tester) async {
      await pumpForm(tester);
      await tester.enterText(field('odometer'), '125000');
      expect(
        tester.widget<TextField>(field('odometer')).keyboardType,
        const TextInputType.numberWithOptions(),
      );
      await tester.ensureVisible(find.byKey(const ValueKey('fuel-type')));
      await tester.tap(find.byKey(const ValueKey('fuel-type')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Diesel').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(field('liters'));
      await tester.enterText(field('liters'), '42.50');
      await tester.ensureVisible(field('price-per-liter'));
      await tester.enterText(field('price-per-liter'), '6,49');
      expect(
        tester.widget<TextField>(field('liters')).keyboardType,
        const TextInputType.numberWithOptions(decimal: true),
      );
      await tester.ensureVisible(find.byType(SwitchListTile));
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isTrue,
      );
      expect(find.text('Diesel'), findsOneWidget);
      expect(
        tester.widget<TextField>(field('liters')).controller!.text,
        '42,50',
      );
      expect(
        tester.widget<TextField>(field('price-per-liter')).controller!.text,
        '6,49',
      );
      expect(find.text('275,83 zł'), findsOneWidget);
    },
  );

  testWidgets('Tryb edycji wypełnia wszystkie pola bez zapisywania wpisu', (
    tester,
  ) async {
    await pumpForm(
      tester,
      values: RefuelingFormValues(
        dateTime: DateTime(2026, 10, 15, 12, 45),
        odometer: '125000',
        fuel: FuelOption.lpg,
        liters: '30.5',
        pricePerLiter: '3.19',
        fullTank: true,
        station: 'Stacja testowa',
        note: 'Notatka testowa',
      ),
    );
    expect(find.text('Edytuj tankowanie'), findsOneWidget);
    expect(find.text('LPG'), findsOneWidget);
    expect(
      tester
          .widget<FormPickerButton>(
            find.byKey(const ValueKey('refueling-time')),
          )
          .value,
      '12:45',
    );
    expect(
      tester.widget<TextField>(field('odometer')).controller!.text,
      '125000',
    );
    expect(tester.widget<TextField>(field('liters')).controller!.text, '30,5');
    expect(
      tester.widget<TextField>(field('price-per-liter')).controller!.text,
      '3,19',
    );
    expect(
      tester.widget<TextField>(field('station')).controller!.text,
      'Stacja testowa',
    );
    expect(
      tester.widget<TextField>(field('note')).controller!.text,
      'Notatka testowa',
    );
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      isTrue,
    );
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Zapisz zmiany'),
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets(
    'Zmienia datę i godzinę, a anulowanie zachowuje poprzedni wybór',
    (tester) async {
      await pumpForm(
        tester,
        values: RefuelingFormValues(dateTime: DateTime(2026, 10, 1, 8, 30)),
      );
      final localizations = MaterialLocalizations.of(
        tester.element(find.byType(Scaffold)),
      );
      await tester.tap(find.byKey(const ValueKey('refueling-date')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(localizations.inputDateModeButtonLabel));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(DatePickerDialog),
          matching: find.byType(TextField),
        ),
        localizations.formatCompactDate(DateTime(2026, 10, 15)),
      );
      await tester.tap(find.text(localizations.okButtonLabel));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FormPickerButton>(
              find.byKey(const ValueKey('refueling-date')),
            )
            .value,
        localizations.formatCompactDate(DateTime(2026, 10, 15)),
      );
      await tester.tap(find.byKey(const ValueKey('refueling-time')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(localizations.inputTimeModeButtonLabel));
      await tester.pumpAndSettle();
      final timeFields = find.descendant(
        of: find.byType(TimePickerDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(timeFields.at(0), '14');
      await tester.enterText(timeFields.at(1), '25');
      await tester.tap(find.text(localizations.okButtonLabel));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FormPickerButton>(
              find.byKey(const ValueKey('refueling-time')),
            )
            .value,
        '14:25',
      );
      await tester.tap(find.byKey(const ValueKey('refueling-time')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(localizations.cancelButtonLabel));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FormPickerButton>(
              find.byKey(const ValueKey('refueling-time')),
            )
            .value,
        '14:25',
      );
    },
  );

  testWidgets('Notatka pozostaje dostępna przy otwartej klawiaturze', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    await pumpForm(tester);
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    await tester.pumpAndSettle();
    await tester.ensureVisible(field('note'));
    await tester.enterText(field('note'), 'Notatka przy otwartej klawiaturze');
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(field('note')).controller!.text,
      'Notatka przy otwartej klawiaturze',
    );
    expect(tester.getBottomRight(field('note')).dy, lessThanOrEqualTo(360));
    expect(find.byTooltip('Ukryj klawiaturę'), findsOneWidget);
    await tester.tap(find.byTooltip('Ukryj klawiaturę'));
    await tester.pumpAndSettle();
    final noteEditor = tester.widget<EditableText>(
      find.descendant(of: field('note'), matching: find.byType(EditableText)),
    );
    expect(noteEditor.focusNode.hasFocus, isFalse);
    expect(tester.takeException(), isNull);
  });
}
