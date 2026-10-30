import 'package:fueltrack/models/fuel_type.dart';
import 'package:fueltrack/models/refueling.dart';

// Wyłącznie dane testowe. 5000 codziennych wpisów mieści się w latach 2010–2023.
List<Refueling> performanceRecords(int count) => List.generate(
  count,
  (index) => Refueling(
    id: index + 1,
    refueledAtUtc: DateTime.utc(2010, 1, 1, 12).add(Duration(days: index)),
    utcOffsetMinutes: 60,
    odometerKm: 10000 + index * 150,
    volumeMl: index % 3 == 0 ? 40000 : 10000,
    pricePerLiterGrosz: 649,
    fuelType: FuelType.petrol,
    fullTank: index % 3 == 0,
    stationName: 'Stacja testowa ${index % 12}',
    note: index % 100 == 0
        ? 'Dłuższa notatka testowa. ' * 25
        : 'Tylko izolowany pomiar wydajności',
  ),
);

double median(List<int> microseconds) {
  final sorted = [...microseconds]..sort();
  return sorted[sorted.length ~/ 2] / 1000;
}
