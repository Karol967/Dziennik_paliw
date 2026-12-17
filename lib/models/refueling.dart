// tutaj opisujemy dane jednego tankowania i sposób zapisu w bazie

import 'fuel_type.dart';

// każdy obiekt opisuje jedno tankowanie i po utworzeniu ma stałe wartości
class Refueling {
  // tworzy wpis i sprawdza czy podane wartości mają sens
  Refueling({
    this.id,
    required DateTime refueledAtUtc,
    required this.utcOffsetMinutes,
    required this.odometerKm,
    required this.volumeMl,
    required this.pricePerLiterGrosz,
    required this.fuelType,
    required this.fullTank,
    // te pola można zostawić puste
    this.stationName,
    this.note,
    this.locationAddress,
    this.latitude,
    this.longitude,
  }) : refueledAtUtc = DateTime.fromMillisecondsSinceEpoch(
         // zachowujemy sam moment i pomijamy dokładność poniżej milisekundy
         refueledAtUtc.millisecondsSinceEpoch,
         isUtc: true,
       ) {
    // nowy wpis może nie mieć id ale istniejący musi mieć dodatni numer
    if (id != null && id! <= 0) {
      throw ArgumentError.value(id, 'id', 'ID musi być dodatnie.');
    }
    // różnica względem utc może wynosić do czternastu godzin
    if (utcOffsetMinutes < -840 || utcOffsetMinutes > 840) {
      throw ArgumentError.value(utcOffsetMinutes, 'utcOffsetMinutes');
    }
    // przebieg może zaczynać się od zera
    if (odometerKm < 0) {
      throw ArgumentError.value(odometerKm, 'odometerKm');
    }
    // ilość paliwa i cena za litr muszą być dodatnie
    if (volumeMl <= 0) {
      throw ArgumentError.value(volumeMl, 'volumeMl');
    }
    if (pricePerLiterGrosz <= 0) {
      throw ArgumentError.value(pricePerLiterGrosz, 'pricePerLiterGrosz');
    }
    // współrzędne podajemy razem albo zostawiamy obie puste
    if ((latitude == null) != (longitude == null)) {
      throw ArgumentError('Współrzędne muszą tworzyć pełną parę.');
    }
    // szerokość i długość muszą mieścić się w swoich zakresach
    if (latitude != null &&
        (!latitude!.isFinite || latitude! < -90 || latitude! > 90)) {
      throw ArgumentError.value(latitude, 'latitude');
    }
    if (longitude != null &&
        (!longitude!.isFinite || longitude! < -180 || longitude! > 180)) {
      throw ArgumentError.value(longitude, 'longitude');
    }
  }

  final int? id;

  /// zapisujemy czas tankowania w utc z dokładnością do milisekund
  final DateTime refueledAtUtc;

  /// to przesunięcie pozwala pokazać godzinę ze strefy w której zapisano tankowanie
  final int utcOffsetMinutes;
  // przebieg zapisujemy w pełnych kilometrach
  final int odometerKm;
  // przechowujemy mililitry i grosze jako całe liczby dla dokładnych obliczeń
  final int volumeMl;
  final int pricePerLiterGrosz;
  final FuelType fuelType;
  final bool fullTank;
  final String? stationName;
  final String? note;
  final String? locationAddress;
  final double? latitude;
  final double? longitude;

  // tworzy tankowanie z wiersza odczytanego z bazy
  factory Refueling.fromMap(Map<String, Object?> row) {
    // sqlite przechowuje stan pełnego baku jako zero albo jeden
    final fullTank = row['full_tank'] as int;
    if (fullTank != 0 && fullTank != 1) {
      throw const FormatException('Niepoprawna wartość full_tank.');
    }
    return Refueling(
      id: row['id'] as int?,
      // odtwarzamy zapisaną chwilę z liczby milisekund
      refueledAtUtc: DateTime.fromMillisecondsSinceEpoch(
        row['refueled_at_utc_ms'] as int,
        isUtc: true,
      ),
      utcOffsetMinutes: row['utc_offset_minutes'] as int,
      odometerKm: row['odometer_km'] as int,
      volumeMl: row['volume_ml'] as int,
      pricePerLiterGrosz: row['price_per_liter_grosz'] as int,
      // kod z bazy zamieniamy z powrotem na rodzaj paliwa
      fuelType: FuelType.fromCode(row['fuel_type'] as String),
      fullTank: fullTank == 1,
      stationName: row['station_name'] as String?,
      note: row['note'] as String?,
      locationAddress: row['location_address'] as String?,
      // baza może oddać współrzędne jako liczby całkowite więc zamieniamy je na double
      latitude: (row['latitude'] as num?)?.toDouble(),
      longitude: (row['longitude'] as num?)?.toDouble(),
    );
  }

  // przygotowuje pola tankowania do zapisu w bazie
  Map<String, Object?> toMap() => {
    // nowy wpis dostanie id w bazie więc nie wysyłamy pustego id
    if (id != null) 'id': id,
    'refueled_at_utc_ms': refueledAtUtc.millisecondsSinceEpoch,
    'utc_offset_minutes': utcOffsetMinutes,
    'odometer_km': odometerKm,
    'volume_ml': volumeMl,
    'price_per_liter_grosz': pricePerLiterGrosz,
    // zapisujemy stały kod paliwa zamiast nazwy z ekranu
    'fuel_type': fuelType.code,
    // stan pełnego baku zamieniamy na liczbę do zapisu
    'full_tank': fullTank ? 1 : 0,
    'station_name': stationName,
    'note': note,
    'location_address': locationAddress,
    'latitude': latitude,
    'longitude': longitude,
  };

  /// tworzy kopię wpisu z nadanym id
  Refueling withId(int id) => Refueling(
    // po dodaniu wpisu podmieniamy tylko id a pozostałe dane kopiujemy
    id: id,
    refueledAtUtc: refueledAtUtc,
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
}
