import '../../logic/exact_ratio.dart';
import '../../logic/fuel_statistics.dart';
import '../../models/fuel_type.dart';

class PolishNumbers {
  static String integer(BigInt value) => value.toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ' ',
  );
  static String decimal(BigInt units, int places) {
    final digits = units.toString().padLeft(places + 1, '0');
    final whole = BigInt.parse(digits.substring(0, digits.length - places));
    return '${integer(whole)},${digits.substring(digits.length - places)}';
  }

  static String money(BigInt cents) => decimal(cents, 2);
  static String? consumption(ExactRatio? ratio) =>
      ratio == null ? null : decimal(ratio.roundHalfUp(decimalPlaces: 2), 2);
  static String? estimatedMoney(ExactRatio? ratio) =>
      ratio == null ? null : '≈ ${money(ratio.roundHalfUp())}';
}

String fuelLabel(FuelType fuel) => switch (fuel) {
  FuelType.petrol => 'Benzyna',
  FuelType.diesel => 'Diesel',
  FuelType.lpg => 'LPG',
};

String measurementExplanation(FuelStatistics statistics, {FuelType? fuel}) {
  final selected = fuel == null
      ? statistics.measurement
      : statistics.measurementForFuel(fuel);
  if (fuel == null && selected.fuelTypes.length > 1) {
    return 'Spalanie dotyczy różnych paliw. Wybierz rodzaj paliwa w Statystykach. Koszt 100 km jest szacunkowy.';
  }
  if (selected.intervals.isNotEmpty) {
    return 'Pomiar: ${fuelLabel(selected.fuelTypes.single)}. Uwzględniamy poprawne odcinki między pełnymi tankowaniami. Koszt 100 km jest szacunkowy, według cen uzupełnień.';
  }
  final prefix = fuel == null ? '' : '${fuelLabel(fuel)}: ';
  if (fuel != null && statistics.usableIntervals.isNotEmpty) {
    return '${prefix}brak poprawnego odcinka dla wybranego paliwa. Potrzebne są co najmniej dwa pełne tankowania tego paliwa i dodatni dystans.';
  }
  if (statistics.intervals.any(
    (i) => i.exclusion == MeasurementExclusion.mixedFuels,
  )) {
    return '${prefix}brak poprawnego pomiaru. Odcinki mieszające paliwa są pomijane. Potrzebne są dwa pełne tankowania jednego paliwa i dodatni dystans.';
  }
  if (statistics.intervals.isNotEmpty) {
    return '${prefix}brak poprawnego odcinka. Sprawdź daty i przebiegi pełnych tankowań; pomijamy zerowy dystans i niepewną kolejność wpisów.';
  }
  return '${prefix}do obliczenia spalania i kosztu 100 km potrzebne są co najmniej dwa pełne tankowania jednego paliwa i dodatni dystans.';
}
