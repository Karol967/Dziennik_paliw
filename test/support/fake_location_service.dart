import 'dart:async';

import 'package:fueltrack/services/location_service.dart';

class FakeLocationService implements LocationService {
  LocationFix result = LocationFix(
    latitude: 52.2297,
    longitude: 21.0122,
    accuracyMeters: 5,
  );
  Object? error;
  Completer<LocationFix>? gate;
  Completer<LocationFix>? _active;
  bool completeOnCancel = true;
  int calls = 0;
  int cancels = 0;
  int appSettings = 0;
  int locationSettings = 0;
  bool settingsResult = true;
  @override
  Future<LocationFix> fetch() async {
    calls++;
    if (error != null) throw error!;
    final current = gate;
    _active = current;
    try {
      return current == null ? result : await current.future;
    } finally {
      if (identical(_active, current)) _active = null;
    }
  }

  @override
  Future<void> cancel() async {
    cancels++;
    if (completeOnCancel && _active != null && !_active!.isCompleted) {
      _active!.completeError(
        const LocationFailure(LocationFailureKind.cancelled),
      );
    }
  }

  @override
  Future<bool> openAppSettings() async {
    appSettings++;
    return settingsResult;
  }

  @override
  Future<bool> openLocationSettings() async {
    locationSettings++;
    return settingsResult;
  }
}
