import 'package:flutter_test/flutter_test.dart';
import 'package:fueltrack/models/fuel_type.dart';
import 'package:fueltrack/models/refueling.dart';

import '../fixtures/refueling_records.dart';

void main() {
  test('Identyfikatory paliwa są stabilnymi kodami, nie indeksami enum', () {
    expect(FuelType.petrol.code, 'petrol');
    expect(FuelType.diesel.code, 'diesel');
    expect(FuelType.lpg.code, 'lpg');
    expect(FuelType.fromCode('petrol'), FuelType.petrol);
    expect(FuelType.fromCode('diesel'), FuelType.diesel);
    expect(FuelType.fromCode('lpg'), FuelType.lpg);
    for (final code in ['', 'Benzyna', 'gasoline', 'DIESEL', '0']) {
      expect(() => FuelType.fromCode(code), throwsFormatException);
    }
  });

  test('Mapowanie zachowuje wszystkie pola i dokładne jednostki całkowite', () {
    final row = <String, Object?>{
      'id': 7,
      'refueled_at_utc_ms': 0,
      'utc_offset_minutes': 60,
      'odometer_km': 125000,
      'volume_ml': 42501,
      'price_per_liter_grosz': 649,
      'fuel_type': 'diesel',
      'full_tank': 1,
      'station_name': 'Stacja Północna',
      'note': 'Notatka\nz nową linią',
      'location_address': 'Adres stacji',
      'latitude': 52.2297,
      'longitude': 21.0122,
    };
    final record = Refueling.fromMap(row);
    expect(record.id, 7);
    expect(record.refueledAtUtc, DateTime.utc(1970));
    expect(record.utcOffsetMinutes, 60);
    expect(record.odometerKm, 125000);
    expect(record.volumeMl, 42501);
    expect(record.pricePerLiterGrosz, 649);
    expect(record.fuelType, FuelType.diesel);
    expect(record.fullTank, isTrue);
    expect(record.stationName, 'Stacja Północna');
    expect(record.note, 'Notatka\nz nową linią');
    expect(record.locationAddress, 'Adres stacji');
    expect(record.latitude, 52.2297);
    expect(record.longitude, 21.0122);
    expect(record.toMap(), row);
  });

  test('Nowy wpis nie przesyła ID, a withId nie zmienia oryginału', () {
    final draft = refuelingRecord();
    final saved = draft.withId(12);
    expect(draft.id, isNull);
    expect(draft.toMap(), isNot(contains('id')));
    expect(saved.toMap(), {...draft.toMap(), 'id': 12});
    expect(() => draft.withId(0), throwsArgumentError);
  });

  test('Brak opcjonalnych wartości i częściowy bak przechodzą mapowanie', () {
    final record = refuelingRecord(
      stationName: null,
      note: null,
      locationAddress: null,
      latitude: null,
      longitude: null,
      fullTank: false,
    );
    final restored = Refueling.fromMap(record.toMap());
    expect(restored.toMap(), record.toMap());
    expect(restored.stationName, isNull);
    expect(restored.latitude, isNull);
    expect(restored.longitude, isNull);
    expect(restored.fullTank, isFalse);
    expect(restored.toMap()['full_tank'], 0);
  });

  test(
    'Moment UTC i przesunięcie są zachowane z dokładnością do milisekund',
    () {
      final record = refuelingRecord(
        refueledAtUtc: DateTime.parse('2026-10-29T13:30:00.123456+02:00'),
        utcOffsetMinutes: 120,
      );
      expect(record.refueledAtUtc.isUtc, isTrue);
      expect(record.refueledAtUtc, DateTime.utc(2026, 10, 29, 11, 30, 0, 123));
      expect(Refueling.fromMap(record.toMap()).utcOffsetMinutes, 120);
    },
  );

  test('Model odrzuca niepoprawne ID, jednostki i przesunięcie strefy', () {
    final invalid = <Refueling Function()>[
      () => refuelingRecord(id: 0),
      () => refuelingRecord(id: -1),
      () => refuelingRecord(odometerKm: -1),
      () => refuelingRecord(volumeMl: 0),
      () => refuelingRecord(volumeMl: -1),
      () => refuelingRecord(pricePerLiterGrosz: 0),
      () => refuelingRecord(pricePerLiterGrosz: -1),
      () => refuelingRecord(utcOffsetMinutes: -841),
      () => refuelingRecord(utcOffsetMinutes: 841),
    ];
    for (final create in invalid) {
      expect(create, throwsArgumentError);
    }
  });

  test('Akceptuje minimalne jednostki i graniczne współrzędne', () {
    for (final coordinates in [(-90.0, -180.0), (90.0, 180.0), (0.0, 0.0)]) {
      final record = refuelingRecord(
        odometerKm: 0,
        volumeMl: 1,
        pricePerLiterGrosz: 1,
        latitude: coordinates.$1,
        longitude: coordinates.$2,
      );
      expect(record.volumeMl, 1);
      expect(Refueling.fromMap(record.toMap()).latitude, coordinates.$1);
    }
    expect(refuelingRecord(utcOffsetMinutes: -840).utcOffsetMinutes, -840);
    expect(refuelingRecord(utcOffsetMinutes: 840).utcOffsetMinutes, 840);
  });

  test('Odrzuca niepełną parę współrzędnych', () {
    expect(() => refuelingRecord(latitude: null), throwsArgumentError);
    expect(() => refuelingRecord(longitude: null), throwsArgumentError);
  });

  test('Odrzuca przekroczone zakresy i niekończone wartości GPS', () {
    for (final latitude in [
      -90.001,
      90.001,
      double.nan,
      double.infinity,
      double.negativeInfinity,
    ]) {
      expect(() => refuelingRecord(latitude: latitude), throwsArgumentError);
    }
    for (final longitude in [
      -180.001,
      180.001,
      double.nan,
      double.infinity,
      double.negativeInfinity,
    ]) {
      expect(() => refuelingRecord(longitude: longitude), throwsArgumentError);
    }
  });

  test(
    'Nie interpretuje niepoprawnego kodu ani flagi jako poprawnych danych',
    () {
      expect(
        () => Refueling.fromMap({...refuelingRecord().toMap(), 'full_tank': 2}),
        throwsFormatException,
      );
      expect(
        () => Refueling.fromMap({
          ...refuelingRecord().toMap(),
          'fuel_type': 'unknown',
        }),
        throwsFormatException,
      );
    },
  );
}
