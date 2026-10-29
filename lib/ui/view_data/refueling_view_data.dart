/// Dane prezentacyjne wpisu. Liczby są już sformatowanym tekstem;
/// obliczenia i mapowanie z bazy dołączymy w kolejnych etapach.
class RefuelingViewData {
  const RefuelingViewData({
    required this.dateTime,
    required this.fuel,
    required this.cost,
    required this.liters,
    required this.odometer,
    required this.pricePerLiter,
    required this.fullTank,
    this.station,
    this.note,
    this.address,
    this.latitude,
    this.longitude,
  });

  final DateTime dateTime;
  final String fuel;
  final String cost;
  final String liters;
  final String odometer;
  final String pricePerLiter;
  final bool fullTank;
  final String? station;
  final String? note;
  final String? address;
  final String? latitude;
  final String? longitude;

  String get stationOrFuel =>
      station?.trim().isNotEmpty == true ? station!.trim() : fuel;
}
