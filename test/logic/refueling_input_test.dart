import 'package:flutter_test/flutter_test.dart';
import 'package:fueltrack/logic/refueling_input.dart';
import 'package:fueltrack/models/fuel_type.dart';

void main() {
  test('Konwertuje przecinek i kropkę dokładnie, bez obliczeń double', () {
    for (final value in ['42,501', '42.501', ' 042,501 ']) {
      expect(RefuelingInput.parseLiters(value), 42501);
    }
    expect(RefuelingInput.parsePrice('6,49'), 649);
    expect(RefuelingInput.parsePrice('6.49'), 649);
    expect(RefuelingInput.parseLiters('0,001'), 1);
    expect(RefuelingInput.parsePrice('0,01'), 1);
    expect(RefuelingInput.parseOdometer('0'), 0);
  });

  test('Nie zaokrągla nadmiarowych miejsc i odrzuca błędne dane', () {
    for (final value in [
      '',
      '-1',
      '0',
      '0,000',
      '1,2345',
      'abc',
      '1,2.3',
      '1e3',
      '1,',
    ]) {
      expect(
        () => RefuelingInput.parseLiters(value),
        throwsFormatException,
        reason: value,
      );
    }
    for (final value in ['', '-1', '0', '1,234', 'NaN', 'Infinity']) {
      expect(() => RefuelingInput.parsePrice(value), throwsFormatException);
    }
    for (final value in ['', '-1', '1,0', '1.0', 'abc']) {
      expect(() => RefuelingInput.parseOdometer(value), throwsFormatException);
    }
  });

  test('Sprawdza granicę 64-bitowego INTEGER po przeliczeniu jednostek', () {
    const max = 9223372036854775807;
    expect(RefuelingInput.parseOdometer('$max'), max);
    expect(RefuelingInput.parseLiters('9223372036854775,807'), max);
    expect(RefuelingInput.parsePrice('92233720368547758,07'), max);
    expect(
      () => RefuelingInput.parseOdometer('9223372036854775808'),
      throwsFormatException,
    );
    expect(
      () => RefuelingInput.parseLiters('9223372036854775,808'),
      throwsFormatException,
    );
    expect(
      () => RefuelingInput.parsePrice('92233720368547758,08'),
      throwsFormatException,
    );
  });

  test('Tworzy kompletny model i normalizuje opcjonalne teksty', () {
    final date = DateTime(2025, 3, 10, 12, 35);
    final entry = RefuelingInput.parse(
      dateTime: date,
      odometer: '125000',
      liters: '42,501',
      price: '6.49',
      fuel: FuelType.diesel,
      fullTank: true,
      station: ' Stacja ',
      note: ' Notatka\nDruga linia ',
    );
    expect(entry.refueledAtUtc, date.toUtc());
    expect(entry.utcOffsetMinutes, date.timeZoneOffset.inMinutes);
    expect(entry.volumeMl, 42501);
    expect(entry.pricePerLiterGrosz, 649);
    expect(entry.fuelType, FuelType.diesel);
    expect(entry.fullTank, isTrue);
    expect(entry.stationName, 'Stacja');
    expect(entry.note, 'Notatka\nDruga linia');
    expect(entry.latitude, isNull);
    expect(entry.longitude, isNull);
    expect(
      RefuelingInput.dateError(DateTime(2030), now: DateTime(2029)),
      isNotNull,
    );
  });
}
