import 'dart:async';

import 'package:fueltrack/services/geocoding_service.dart';
import 'package:fueltrack/services/geocoding_settings.dart';

const geocodingJson =
    '{"features":[{"properties":{"street":"Prosta","housenumber":"1","postcode":"00-001","city":"Warszawa","country":"Polska"}}]}';
const geocodingAddress = 'Prosta 1, 00-001 Warszawa, Polska';

class FakeGeocodingService implements GeocodingService {
  GeocodingResult result = const GeocodingResult(geocodingAddress);
  Object? error;
  Completer<GeocodingResult>? gate;
  int calls = 0, cancels = 0;
  bool disposed = false;
  GeocodingSettings config = GeocodingSettings();
  @override
  Future<GeocodingResult> reverse(double latitude, double longitude) async {
    calls++;
    if (error != null) throw error!;
    return gate == null ? result : gate!.future;
  }

  @override
  Future<void> cancel() async {
    cancels++;
  }

  @override
  Future<GeocodingSettings> settings() async => config;
  @override
  Future<void> configure(GeocodingSettings settings) async {
    config = settings;
  }

  @override
  void dispose() {
    disposed = true;
  }
}
