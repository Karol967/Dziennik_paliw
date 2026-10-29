import '../../models/fuel_type.dart';
import '../../models/refueling.dart';
import '../view_data/refueling_view_mapper.dart';

enum FuelOption {
  gasoline('Benzyna'),
  diesel('Diesel'),
  lpg('LPG');

  const FuelOption(this.label);

  final String label;
}

/// Wartości początkowe formularza, bez zapisu i obliczeń biznesowych.
class RefuelingFormValues {
  factory RefuelingFormValues.fromModel(Refueling entry) => RefuelingFormValues(
    dateTime: entry.refueledAtUtc.add(
      Duration(minutes: entry.utcOffsetMinutes),
    ),
    odometer: entry.odometerKm.toString(),
    fuel: switch (entry.fuelType) {
      FuelType.petrol => FuelOption.gasoline,
      FuelType.diesel => FuelOption.diesel,
      FuelType.lpg => FuelOption.lpg,
    },
    liters: RefuelingViewMapper.decimal(entry.volumeMl, 3),
    pricePerLiter: RefuelingViewMapper.decimal(entry.pricePerLiterGrosz, 2),
    fullTank: entry.fullTank,
    station: entry.stationName ?? '',
    note: entry.note ?? '',
  );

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
