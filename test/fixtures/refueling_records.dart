import 'package:fueltrack/models/fuel_type.dart';
import 'package:fueltrack/models/refueling.dart';

Refueling refuelingRecord({
  int? id,
  DateTime? refueledAtUtc,
  int utcOffsetMinutes = 120,
  int odometerKm = 125000,
  int volumeMl = 42500,
  int pricePerLiterGrosz = 649,
  FuelType fuelType = FuelType.petrol,
  bool fullTank = true,
  String? stationName = 'Stacja Północna',
  String? note = 'Pierwsza linia\nDruga linia',
  String? locationAddress = 'Warszawa, ulica Testowa 1',
  double? latitude = 52.2297,
  double? longitude = 21.0122,
}) => Refueling(
  id: id,
  refueledAtUtc: refueledAtUtc ?? DateTime.utc(2026, 10, 29, 11, 30),
  utcOffsetMinutes: utcOffsetMinutes,
  odometerKm: odometerKm,
  volumeMl: volumeMl,
  pricePerLiterGrosz: pricePerLiterGrosz,
  fuelType: fuelType,
  fullTank: fullTank,
  stationName: stationName,
  note: note,
  locationAddress: locationAddress,
  latitude: latitude,
  longitude: longitude,
);
