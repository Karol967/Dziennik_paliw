// tutaj trzymamy wartości startowe formularza i nazwy paliw widoczne na ekranie

import '../../models/fuel_type.dart';
import '../../models/refueling.dart';
import '../view_data/refueling_view_mapper.dart';

// tu są nazwy paliw pokazywane na liście formularza
enum FuelOption {
  gasoline('Benzyna'),
  diesel('Diesel'),
  lpg('LPG');

  const FuelOption(this.label);

  final String label;
}

// pola mają postać wygodną do pokazania przy dodawaniu i edycji
class RefuelingFormValues {
  // zamienia zapisane tankowanie na wartości do pokazania przy edycji
  factory RefuelingFormValues.fromModel(Refueling entry) => RefuelingFormValues(
    // odtwarzamy lokalną godzinę tankowania używając zapisanego przesunięcia
    dateTime: entry.refueledAtUtc.add(
      Duration(minutes: entry.utcOffsetMinutes),
    ),
    odometer: entry.odometerKm.toString(),
    // zamieniamy rodzaj paliwa z bazy na pozycję z listy formularza
    fuel: switch (entry.fuelType) {
      FuelType.petrol => FuelOption.gasoline,
      FuelType.diesel => FuelOption.diesel,
      FuelType.lpg => FuelOption.lpg,
    },
    // pokazujemy litry i złote zamiast mililitrów i groszy
    liters: RefuelingViewMapper.decimal(entry.volumeMl, 3),
    pricePerLiter: RefuelingViewMapper.decimal(entry.pricePerLiterGrosz, 2),
    fullTank: entry.fullTank,
    // brak nazwy lub notatki staje się pustym polem formularza
    station: entry.stationName ?? '',
    note: entry.note ?? '',
  );

  // bez danych wpisu zaczynamy od pustych pól i domyślnej benzyny
  const RefuelingFormValues({
    required this.dateTime,
    this.odometer = '',
    this.fuel = FuelOption.gasoline,
    this.liters = '',
    this.pricePerLiter = '',
    this.fullTank = false,
    this.station = '',
    this.note = '',
  });

  final DateTime dateTime;
  final String odometer;
  final FuelOption fuel;
  final String liters;
  final String pricePerLiter;
  final bool fullTank;
  final String station;
  final String note;
}
