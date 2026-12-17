// tutaj przygotowujemy liczby i komunikaty wyświetlane w statystykach

import '../../logic/exact_ratio.dart';
import '../../logic/fuel_statistics.dart';
import '../../models/fuel_type.dart';

// tu zamieniamy wyniki obliczeń na liczby do wyświetlenia po polsku
class PolishNumbers {
  // rozdziela tysiące spacjami żeby łatwiej czytać duże liczby
  static String integer(BigInt value) => value.toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ' ',
  );
  // wstawia przecinek według podanej liczby miejsc po przecinku
  static String decimal(BigInt units, int places) {
    // liczba potrzebuje co najmniej jednej cyfry przed przecinkiem
    final digits = units.toString().padLeft(places + 1, '0');
    // spacje dodajemy tylko do części całkowitej
    final whole = BigInt.parse(digits.substring(0, digits.length - places));
    return '${integer(whole)},${digits.substring(digits.length - places)}';
  }

  // zamienia grosze na zapis kwoty w złotych
  static String money(BigInt cents) => decimal(cents, 2);
  // pokazuje spalanie po zaokrągleniu
  static String? consumption(ExactRatio? ratio) =>
      // spalanie wyświetlamy z dwoma miejscami po przecinku jeśli jest wynik
      ratio == null ? null : decimal(ratio.roundHalfUp(decimalPlaces: 2), 2);
  // pokazuje przybliżony koszt po zaokrągleniu
  static String? estimatedMoney(ExactRatio? ratio) =>
      // przed kosztem dodajemy znak przybliżenia
      ratio == null ? null : '≈ ${money(ratio.roundHalfUp())}';
}

// zamienia rodzaj paliwa na nazwę widoczną na ekranie
String fuelLabel(FuelType fuel) => switch (fuel) {
  FuelType.petrol => 'Benzyna',
  FuelType.diesel => 'Diesel',
  FuelType.lpg => 'LPG',
};

// dobiera komunikat o dostępności pomiarów spalania
String measurementExplanation(FuelStatistics statistics, {FuelType? fuel}) {
  // pulpit bierze wspólny pomiar a statystyki mogą wybrać paliwo
  final selected = fuel == null
      ? statistics.measurement
      : statistics.measurementForFuel(fuel);
  // przy kilku paliwach odsyłamy do filtra paliwa w statystykach
  if (fuel == null && selected.fuelTypes.length > 1) {
    return 'Spalanie dotyczy różnych paliw. Wybierz rodzaj paliwa w Statystykach. Koszt 100 km jest szacunkowy.';
  }
  // przy poprawnym pomiarze podajemy paliwo i sposób liczenia kosztu
  if (selected.intervals.isNotEmpty) {
    return 'Pomiar: ${fuelLabel(selected.fuelTypes.single)}. Uwzględniamy poprawne odcinki między pełnymi tankowaniami. Koszt 100 km jest szacunkowy, według cen uzupełnień.';
  }
  final prefix = fuel == null ? '' : '${fuelLabel(fuel)}: ';
  // wyjaśniamy brak odcinków dla paliwa wybranego na ekranie
  if (fuel != null && statistics.usableIntervals.isNotEmpty) {
    return '${prefix}brak poprawnego odcinka dla wybranego paliwa. Potrzebne są co najmniej dwa pełne tankowania tego paliwa i dodatni dystans.';
  }
  // najpierw sprawdzamy czy przyczyną było mieszanie paliw
  if (statistics.intervals.any(
    (i) => i.exclusion == MeasurementExclusion.mixedFuels,
  )) {
    return '${prefix}brak poprawnego pomiaru. Odcinki mieszające paliwa są pomijane. Potrzebne są dwa pełne tankowania jednego paliwa i dodatni dystans.';
  }
  // gdy odcinki są ale zostały odrzucone wskazujemy daty i przebiegi do sprawdzenia
  if (statistics.intervals.isNotEmpty) {
    return '${prefix}brak poprawnego odcinka. Sprawdź daty i przebiegi pełnych tankowań; pomijamy zerowy dystans i niepewną kolejność wpisów.';
  }
  // bez odcinków podajemy minimalne warunki do pomiaru
  return '${prefix}do obliczenia spalania i kosztu 100 km potrzebne są co najmniej dwa pełne tankowania jednego paliwa i dodatni dystans.';
}
