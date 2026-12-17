// tutaj trzymamy dane tankowania gotowe do pokazania na ekranie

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

  // tę datę pokazujemy użytkownikowi w czasie z chwili tankowania
  final DateTime dateTime;
  final int? id;
  // historia może sortować po osobno zapisanym czasie utc
  final DateTime? sortTime;
  // tutaj kwoty i liczby są już zapisane jako tekst do pokazania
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

  // zwraca nazwę stacji albo nazwę paliwa gdy stacja jest pusta
  String get stationOrFuel =>
      station?.trim().isNotEmpty == true ? station!.trim() : fuel;
}
