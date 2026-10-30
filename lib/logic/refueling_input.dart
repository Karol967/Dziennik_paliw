import '../models/fuel_type.dart';
import '../models/refueling.dart';

class RefuelingInput {
  static final _maxInteger = BigInt.parse('9223372036854775807');

  static int parseOdometer(String text) => _parse(text, 0, 'przebieg', false);
  static int parseLiters(String text) => _parse(text, 3, 'ilość paliwa', true);
  static int parsePrice(String text) => _parse(text, 2, 'cenę za litr', true);

  static int _parse(String input, int precision, String name, bool positive) {
    final text = input.trim().replaceAll(',', '.');
    if (text.isEmpty) throw FormatException('Wpisz $name.');
    if (!RegExp(r'^\d+(?:\.\d+)?$').hasMatch(text) ||
        (precision == 0 && text.contains('.'))) {
      throw FormatException(
        precision == 0
            ? 'Wpisz nieujemną liczbę całkowitą.'
            : 'Wpisz poprawną liczbę większą od zera.',
      );
    }
    final parts = text.split('.');
    final fraction = parts.length == 2 ? parts[1] : '';
    if (fraction.length > precision) {
      throw FormatException(
        'Dozwolone są maksymalnie $precision miejsca po przecinku.',
      );
    }
    final digits = '${parts[0]}${fraction.padRight(precision, '0')}';
    final value = BigInt.parse(digits);
    if (value > _maxInteger) {
      throw const FormatException('Wartość jest zbyt duża.');
    }
    if (positive && value == BigInt.zero) {
      throw const FormatException('Wartość musi być większa od zera.');
    }
    return value.toInt();
  }

  static String? numberError(String? value, int Function(String) parse) {
    try {
      parse(value ?? '');
      return null;
    } on FormatException catch (error) {
      return error.message;
    }
  }

  static DateTime asUtc(DateTime calendar, int? offsetMinutes) =>
      offsetMinutes == null
      ? calendar.toUtc()
      : DateTime.utc(
          calendar.year,
          calendar.month,
          calendar.day,
          calendar.hour,
          calendar.minute,
          calendar.second,
          calendar.millisecond,
          calendar.microsecond,
        ).subtract(Duration(minutes: offsetMinutes));

  static String? dateError(
    DateTime dateTime, {
    DateTime? now,
    int? offsetMinutes,
  }) {
    if (asUtc(dateTime, offsetMinutes).isAfter(now ?? DateTime.now())) {
      return 'Data i godzina nie mogą być z przyszłości.';
    }
    if ((offsetMinutes ?? dateTime.timeZoneOffset.inMinutes).abs() > 840) {
      return 'Nieprawidłowa strefa czasowa.';
    }
    return null;
  }

  static Refueling parse({
    required DateTime dateTime,
    required String odometer,
    required String liters,
    required String price,
    required FuelType fuel,
    required bool fullTank,
    required String station,
    required String note,
    Refueling? original,
    bool replaceLocation = false,
    double? latitude,
    double? longitude,
    String? locationAddress,
  }) {
    final error = dateError(
      dateTime,
      offsetMinutes: original?.utcOffsetMinutes,
    );
    if (error != null) throw FormatException(error);
    return Refueling(
      id: original?.id,
      refueledAtUtc: asUtc(dateTime, original?.utcOffsetMinutes),
      utcOffsetMinutes:
          original?.utcOffsetMinutes ?? dateTime.timeZoneOffset.inMinutes,
      odometerKm: parseOdometer(odometer),
      volumeMl: parseLiters(liters),
      pricePerLiterGrosz: parsePrice(price),
      fuelType: fuel,
      fullTank: fullTank,
      stationName: station.trim().isEmpty ? null : station.trim(),
      note: note.trim().isEmpty ? null : note.trim(),
      locationAddress: replaceLocation
          ? (locationAddress == null || locationAddress.trim().isEmpty
                ? null
                : locationAddress.trim())
          : original?.locationAddress,
      latitude: replaceLocation ? latitude : original?.latitude,
      longitude: replaceLocation ? longitude : original?.longitude,
    );
  }
}
