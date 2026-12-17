// tutaj zamieniamy zapisane tankowanie na tekst do pokazania na ekranie

import '../../models/fuel_type.dart';
import '../../models/refueling.dart';
import '../../logic/fuel_statistics.dart';
import 'refueling_view_data.dart';
import 'statistics_presentation.dart';

// ta klasa przygotowuje wspólne dane dla historii i szczegółów
class RefuelingViewMapper {
  // pokazuje liczbę z przecinkiem i odpowiednią liczbą miejsc
  static String decimal(int units, int places) {
    // dopisujemy zera przed liczbą żeby zawsze zostawić cyfrę przed przecinkiem
    final digits = units.toString().padLeft(places + 1, '0');
    return '${digits.substring(0, digits.length - places)},${digits.substring(digits.length - places)}';
  }

  // przygotowuje datę i liczby oraz pozostałe dane do wyświetlenia
  static RefuelingViewData fromModel(Refueling entry) => RefuelingViewData(
    id: entry.id,
    // czas utc zostaje osobno do sortowania
    sortTime: entry.refueledAtUtc,
    // pokazujemy godzinę w strefie zapisanej z tankowaniem
    dateTime: entry.refueledAtUtc.add(
      Duration(minutes: entry.utcOffsetMinutes),
    ),
    // pokazujemy polskie nazwy paliw
    fuel: switch (entry.fuelType) {
      FuelType.petrol => 'Benzyna',
      FuelType.diesel => 'Diesel',
      FuelType.lpg => 'LPG',
    },
    // liczymy koszt znanym wzorem i zamieniamy go na złote do wyświetlenia
    cost: PolishNumbers.money(FuelStatistics.refuelingCostGrosz(entry)),
    liters: decimal(entry.volumeMl, 3),
    // dodajemy spacje między grupami trzech cyfr przebiegu
    odometer: entry.odometerKm.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ' ',
    ),
    pricePerLiter: decimal(entry.pricePerLiterGrosz, 2),
    fullTank: entry.fullTank,
    station: entry.stationName,
    note: entry.note,
    address: entry.locationAddress,
    // we współrzędnych używamy przecinka tak jak w innych liczbach na ekranie
    latitude: entry.latitude?.toString().replaceAll('.', ','),
    longitude: entry.longitude?.toString().replaceAll('.', ','),
  );
}
