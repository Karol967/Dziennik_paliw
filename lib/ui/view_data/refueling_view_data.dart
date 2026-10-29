/// Dane prezentacyjne wpisu, mapowane z modelu na sformatowany tekst.
/// Koszt pozostaje niedostępny do etapu obliczeń.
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
    this.id,
    this.sortTime,
  });

  final DateTime dateTime;
  final int? id;
  final DateTime? sortTime;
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
