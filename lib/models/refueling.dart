import 'fuel_type.dart';

class Refueling {
  Refueling({
    this.id,
    required DateTime refueledAtUtc,
    required this.utcOffsetMinutes,
    required this.odometerKm,
    required this.volumeMl,
    required this.pricePerLiterGrosz,
    required this.fuelType,
    required this.fullTank,
    this.stationName,
    this.note,
    this.locationAddress,
    this.latitude,
    this.longitude,
  }) : refueledAtUtc = DateTime.fromMillisecondsSinceEpoch(
         refueledAtUtc.millisecondsSinceEpoch,
         isUtc: true,
       ) {
    if (id != null && id! <= 0) {
      throw ArgumentError.value(id, 'id', 'ID musi być dodatnie.');
    }
    if (utcOffsetMinutes < -840 || utcOffsetMinutes > 840) {
      throw ArgumentError.value(utcOffsetMinutes, 'utcOffsetMinutes');
    }
    if (odometerKm < 0) {
      throw ArgumentError.value(odometerKm, 'odometerKm');
    }
    if (volumeMl <= 0) {
      throw ArgumentError.value(volumeMl, 'volumeMl');
    }
    if (pricePerLiterGrosz <= 0) {
      throw ArgumentError.value(pricePerLiterGrosz, 'pricePerLiterGrosz');
    }
    if ((latitude == null) != (longitude == null)) {
      throw ArgumentError('Współrzędne muszą tworzyć pełną parę.');
    }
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

  /// Moment tankowania, zapisany w UTC z dokładnością do milisekund.
  final DateTime refueledAtUtc;

  /// Zachowuje strefę wpisu niezależnie od późniejszej strefy telefonu.
  final int utcOffsetMinutes;
  final int odometerKm;
  final int volumeMl;
  final int pricePerLiterGrosz;
  final FuelType fuelType;
  final bool fullTank;
  final String? stationName;
  final String? note;
  final String? locationAddress;
  final double? latitude;
  final double? longitude;

  factory Refueling.fromMap(Map<String, Object?> row) {
    final fullTank = row['full_tank'] as int;
    if (fullTank != 0 && fullTank != 1) {
      throw const FormatException('Niepoprawna wartość full_tank.');
    }
    return Refueling(
      id: row['id'] as int?,
      refueledAtUtc: DateTime.fromMillisecondsSinceEpoch(
        row['refueled_at_utc_ms'] as int,
        isUtc: true,
      ),
      utcOffsetMinutes: row['utc_offset_minutes'] as int,
      odometerKm: row['odometer_km'] as int,
      volumeMl: row['volume_ml'] as int,
      pricePerLiterGrosz: row['price_per_liter_grosz'] as int,
      fuelType: FuelType.fromCode(row['fuel_type'] as String),
      fullTank: fullTank == 1,
      stationName: row['station_name'] as String?,
      note: row['note'] as String?,
      locationAddress: row['location_address'] as String?,
      latitude: (row['latitude'] as num?)?.toDouble(),
      longitude: (row['longitude'] as num?)?.toDouble(),
    );
  }

  Map<String, Object?> toMap() => {
    if (id != null) 'id': id,
    'refueled_at_utc_ms': refueledAtUtc.millisecondsSinceEpoch,
    'utc_offset_minutes': utcOffsetMinutes,
    'odometer_km': odometerKm,
    'volume_ml': volumeMl,
    'price_per_liter_grosz': pricePerLiterGrosz,
    'fuel_type': fuelType.code,
    'full_tank': fullTank ? 1 : 0,
    'station_name': stationName,
    'note': note,
    'location_address': locationAddress,
    'latitude': latitude,
    'longitude': longitude,
  };

  /// Zwraca zapisany wpis, pozostawiając oryginalny obiekt bez zmian.
  Refueling withId(int id) => Refueling(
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
