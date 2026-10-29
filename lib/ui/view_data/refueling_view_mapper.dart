import '../../models/fuel_type.dart';
import '../../models/refueling.dart';
import '../../logic/fuel_statistics.dart';
import 'refueling_view_data.dart';
import 'statistics_presentation.dart';

class RefuelingViewMapper {
  static String decimal(int units, int places) {
    final digits = units.toString().padLeft(places + 1, '0');
    return '${digits.substring(0, digits.length - places)},${digits.substring(digits.length - places)}';
  }

  static RefuelingViewData fromModel(Refueling entry) => RefuelingViewData(
    id: entry.id,
    sortTime: entry.refueledAtUtc,
    // To pola kalendarza w strefie wpisu, nie nowy moment w strefie telefonu.
    dateTime: entry.refueledAtUtc.add(
      Duration(minutes: entry.utcOffsetMinutes),
    ),
    fuel: switch (entry.fuelType) {
      FuelType.petrol => 'Benzyna',
      FuelType.diesel => 'Diesel',
      FuelType.lpg => 'LPG',
    },
    cost: PolishNumbers.money(FuelStatistics.refuelingCostGrosz(entry)),
    liters: decimal(entry.volumeMl, 3),
    odometer: entry.odometerKm.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ' ',
    ),
    pricePerLiter: decimal(entry.pricePerLiterGrosz, 2),
    fullTank: entry.fullTank,
    station: entry.stationName,
    note: entry.note,
    address: entry.locationAddress,
    latitude: entry.latitude?.toString().replaceAll('.', ','),
    longitude: entry.longitude?.toString().replaceAll('.', ','),
  );
}
