// tutaj sprawdzamy dane z formularza i zamieniamy je na gotowy wpis

import '../models/fuel_type.dart';
import '../models/refueling.dart';

// ta klasa zamienia tekst z ekranu na liczby i dane do zapisu
class RefuelingInput {
  // to największa liczba całkowita którą zapisze sqlite
  static final _maxInteger = BigInt.parse('9223372036854775807');

  // zamienia wpisany przebieg na całe kilometry
  static int parseOdometer(String text) => _parse(text, 0, 'przebieg', false);
  // zamienia wpisane litry na mililitry
  static int parseLiters(String text) => _parse(text, 3, 'ilość paliwa', true);
  // zamienia wpisaną cenę za litr na grosze
  static int parsePrice(String text) => _parse(text, 2, 'cenę za litr', true);

  // sprawdza zapis liczby i przelicza ją na jednostkę używaną w bazie
  static int _parse(String input, int precision, String name, bool positive) {
    // usuwamy spacje z brzegów i ujednolicamy zapis przecinka
    final text = input.trim().replaceAll(',', '.');
    if (text.isEmpty) throw FormatException('Wpisz $name.');
    // dopuszczamy tylko cyfry i część dziesiętną tam gdzie jest potrzebna
    if (!RegExp(r'^\d+(?:\.\d+)?$').hasMatch(text) ||
        (precision == 0 && text.contains('.'))) {
      throw FormatException(
        precision == 0
            ? 'Wpisz nieujemną liczbę całkowitą.'
            : 'Wpisz poprawną liczbę większą od zera.',
      );
    }
    // dzielimy zapis na część całkowitą i część po przecinku
    final parts = text.split('.');
    final fraction = parts.length == 2 ? parts[1] : '';
    // zbyt wiele cyfr po przecinku oznacza błąd
    if (fraction.length > precision) {
      throw FormatException(
        'Dozwolone są maksymalnie $precision miejsca po przecinku.',
      );
    }
    // dopisujemy brakujące zera żeby otrzymać pełne mililitry albo grosze
    final digits = '${parts[0]}${fraction.padRight(precision, '0')}';
    // najpierw czytamy dużą liczbę żeby móc bezpiecznie sprawdzić zakres
    final value = BigInt.parse(digits);
    if (value > _maxInteger) {
      throw const FormatException('Wartość jest zbyt duża.');
    }
    // cena i ilość muszą być większe od zera
    if (positive && value == BigInt.zero) {
      throw const FormatException('Wartość musi być większa od zera.');
    }
    return value.toInt();
  }

  // zwraca komunikat do formularza gdy liczba jest błędna
  static String? numberError(String? value, int Function(String) parse) {
    try {
      // puste pole sprawdzamy tak samo jak pusty tekst
      parse(value ?? '');
      return null;
    } on FormatException catch (error) {
      // tekst błędu trafia bezpośrednio pod pole
      return error.message;
    }
  }

  // przelicza datę i godzinę na wspólny czas utc
  static DateTime asUtc(DateTime calendar, int? offsetMinutes) =>
      offsetMinutes == null
      // przy nowym wpisie korzystamy ze strefy ustawionej w telefonie
      ? calendar.toUtc()
      // przy edycji przeliczamy godzinę według przesunięcia zapisanego w starym wpisie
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

  // sprawdza czy data nie jest z przyszłości i czy przesunięcie czasu jest poprawne
  static String? dateError(
    DateTime dateTime, {
    DateTime? now,
    int? offsetMinutes,
  }) {
    // porównujemy rzeczywisty moment z aktualnym czasem
    if (asUtc(dateTime, offsetMinutes).isAfter(now ?? DateTime.now())) {
      return 'Data i godzina nie mogą być z przyszłości.';
    }
    // przesunięcie strefy może wynosić najwyżej czternaście godzin
    if ((offsetMinutes ?? dateTime.timeZoneOffset.inMinutes).abs() > 840) {
      return 'Nieprawidłowa strefa czasowa.';
    }
    return null;
  }

  // zbiera sprawdzone pola z formularza w jeden wpis tankowania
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
      // podczas edycji zostawiamy dotychczasowe id
      id: original?.id,
      refueledAtUtc: asUtc(dateTime, original?.utcOffsetMinutes),
      // zapisujemy przesunięcie czasu żeby później pokazać tę samą lokalną godzinę
      utcOffsetMinutes:
          original?.utcOffsetMinutes ?? dateTime.timeZoneOffset.inMinutes,
      // każdą liczbę przeliczamy na jednostkę używaną w bazie
      odometerKm: parseOdometer(odometer),
      volumeMl: parseLiters(liters),
      pricePerLiterGrosz: parsePrice(price),
      fuelType: fuel,
      fullTank: fullTank,
      // puste pola opisowe zapisujemy jako brak wartości
      stationName: station.trim().isEmpty ? null : station.trim(),
      note: note.trim().isEmpty ? null : note.trim(),
      // jeśli formularz aktualizuje lokalizację bierzemy adres z formularza
      locationAddress: replaceLocation
          ? (locationAddress == null || locationAddress.trim().isEmpty
                ? null
                : locationAddress.trim())
          : original?.locationAddress,
      // tak samo wybieramy nowe albo dotychczasowe współrzędne
      latitude: replaceLocation ? latitude : original?.latitude,
      longitude: replaceLocation ? longitude : original?.longitude,
    );
  }
}
