import 'dart:io';

import 'package:fueltrack/services/geocoding_service.dart';

// Ręczna, świadoma próba. Nie jest importowana przez aplikację ani testy.
Future<void> main(List<String> arguments) async {
  if (arguments.length != 1 || arguments.single != '--live-check') {
    stderr.writeln(
      'Użycie: dart run tool/check_geocoding.dart --live-check\nWysyła JEDNO zapytanie dla publicznego punktu w centrum Warszawy do Photon.',
    );
    exitCode = 64;
    return;
  }
  final api = HttpGeocodingService();
  try {
    final result = await api.reverse(52.2297, 21.0122);
    stdout.writeln(
      'Photon HTTPS: OK\nPrzybliżony adres: ${result.address}\nDane: © OpenStreetMap contributors (ODbL), https://www.openstreetmap.org/copyright',
    );
  } on GeocodingFailure catch (error) {
    stderr.writeln(error.message);
    exitCode = 1;
  } finally {
    api.dispose();
  }
}
