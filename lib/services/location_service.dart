import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

enum LocationFailureKind {
  denied,
  deniedForever,
  disabled,
  timeout,
  cancelled,
  unavailable,
  stale,
  busy,
}

class LocationFailure implements Exception {
  const LocationFailure(this.kind);
  final LocationFailureKind kind;
  String get message => switch (kind) {
    LocationFailureKind.denied => 'Nie udzielono dostępu do lokalizacji. Możesz zapisać tankowanie bez GPS.',
    LocationFailureKind.deniedForever => 'Dostęp do lokalizacji jest zablokowany. Możesz zmienić uprawnienie w ustawieniach aplikacji.',
    LocationFailureKind.disabled => 'Usługi lokalizacji są wyłączone. Włącz je w ustawieniach i spróbuj ponownie.',
    LocationFailureKind.timeout => 'Przekroczono czas oczekiwania na lokalizację. Spróbuj ponownie, najlepiej na otwartej przestrzeni.',
    LocationFailureKind.cancelled => 'Pobieranie lokalizacji anulowano.',
    LocationFailureKind.stale => 'Telefon zwrócił nieaktualną pozycję. Spróbuj pobrać lokalizację ponownie.',
    LocationFailureKind.busy => 'Trwa już żądanie lokalizacji lub uprawnienia. Poczekaj i spróbuj ponownie.',
    LocationFailureKind.unavailable => 'Nie udało się odczytać lokalizacji. Spróbuj ponownie lub zapisz tankowanie bez GPS.',
  };
}

class LocationFix {
  LocationFix({
    required this.latitude,
    required this.longitude,
    this.accuracyMeters,
    this.approximate = false,
    this.measuredAt,
  }) {
    if (!latitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        !longitude.isFinite ||
        longitude < -180 ||
        longitude > 180) {
      throw ArgumentError('Niepoprawne współrzędne.');
    }
    if (accuracyMeters != null &&
        (!accuracyMeters!.isFinite || accuracyMeters! < 0)) {
      throw ArgumentError('Niepoprawna dokładność.');
    }
  }
  final double latitude;
  final double longitude;
  final double? accuracyMeters;
  final bool approximate;
  final DateTime? measuredAt;
  // Próg ostrzegawczy aplikacji, nie gwarancja wskazania konkretnej stacji.
  bool get requiresConfirmation =>
      approximate || accuracyMeters == null || accuracyMeters! > 100;
}

abstract interface class LocationService {
  Future<LocationFix> fetch();
  Future<void> cancel();
  Future<bool> openAppSettings();
  Future<bool> openLocationSettings();
}

class GeolocatorLocationService implements LocationService {
  GeolocatorLocationService({
    GeolocatorPlatform? platform,
    this.timeout = const Duration(seconds: 20),
  }) : _platform = platform ?? GeolocatorPlatform.instance;
  final GeolocatorPlatform _platform;
  final Duration timeout;
  _LocationRequest? _active;

  @override
  Future<LocationFix> fetch() async {
    if (_active != null) throw const LocationFailure(LocationFailureKind.busy);
    final request = _LocationRequest();
    _active = request;
    try {
      if (!await request.wait(_platform.isLocationServiceEnabled)) {
        throw const LocationFailure(LocationFailureKind.disabled);
      }
      var permission = await request.wait(_platform.checkPermission);
      if (permission == LocationPermission.denied) {
        permission = await request.wait(_platform.requestPermission);
      }
      if (permission == LocationPermission.deniedForever) {
        throw const LocationFailure(LocationFailureKind.deniedForever);
      }
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        throw const LocationFailure(LocationFailureKind.denied);
      }
      LocationAccuracyStatus? accuracy;
      try {
        accuracy = await request.wait(_platform.getLocationAccuracy);
      } on UnsupportedError {
        /* Metadane dokładności są opcjonalne. */
      } on PlatformException {
        /* Odczyt pozycji nadal sprawdzi uprawnienie. */
      }
      request.ensureActive();
      final LocationSettings settings;
      if (defaultTargetPlatform == TargetPlatform.android) {
        settings = AndroidSettings(
          forceLocationManager: true,
          accuracy: LocationAccuracy.high,
          timeLimit: timeout,
        );
      } else if (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS) {
        settings = AppleSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: timeout,
          allowBackgroundLocationUpdates: false,
          showBackgroundLocationIndicator: false,
        );
      } else {
        settings = LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: timeout,
        );
      }
      // Jednorazowy odczyt przez anulowalną subskrypcję. finally kończy ją
      // po pierwszej pozycji, błędzie, limicie czasu albo anulowaniu.
      final iterator = StreamIterator(
        _platform.getPositionStream(locationSettings: settings),
      );
      request.iterator = iterator;
      final available = await request.wait(
        () => iterator.moveNext().timeout(timeout),
      );
      if (!available) {
        throw const LocationFailure(LocationFailureKind.unavailable);
      }
      final position = iterator.current;
      final age = DateTime.now().difference(position.timestamp);
      if (age > const Duration(minutes: 2) ||
          age < const Duration(seconds: -30)) {
        throw const LocationFailure(LocationFailureKind.stale);
      }
      return LocationFix(
        latitude: position.latitude,
        longitude: position.longitude,
        accuracyMeters: position.accuracy.isFinite && position.accuracy > 0
            ? position.accuracy
            : null,
        approximate: accuracy == LocationAccuracyStatus.reduced,
        measuredAt: position.timestamp,
      );
    } on LocationFailure {
      rethrow;
    } on TimeoutException {
      throw const LocationFailure(LocationFailureKind.timeout);
    } on LocationServiceDisabledException {
      throw const LocationFailure(LocationFailureKind.disabled);
    } on PermissionDeniedException {
      throw const LocationFailure(LocationFailureKind.denied);
    } on PermissionRequestInProgressException {
      throw const LocationFailure(LocationFailureKind.busy);
    } catch (_) {
      throw const LocationFailure(LocationFailureKind.unavailable);
    } finally {
      request.cancel();
      await request.iterator?.cancel();
      if (identical(_active, request)) _active = null;
    }
  }

  @override
  Future<void> cancel() async {
    final request = _active;
    if (request == null) return;
    request.cancel();
    await request.iterator?.cancel();
  }

  @override
  Future<bool> openAppSettings() => _platform.openAppSettings();
  @override
  Future<bool> openLocationSettings() => _platform.openLocationSettings();
}

class _LocationRequest {
  final _cancelled = Completer<void>();
  StreamIterator<Position>? iterator;
  void ensureActive() {
    if (_cancelled.isCompleted) {
      throw const LocationFailure(LocationFailureKind.cancelled);
    }
  }

  void cancel() {
    if (!_cancelled.isCompleted) _cancelled.complete();
  }

  Future<T> wait<T>(Future<T> Function() action) {
    ensureActive();
    return Future.any<T>([
      action(),
      _cancelled.future.then<T>(
        (_) => throw const LocationFailure(LocationFailureKind.cancelled),
      ),
    ]);
  }
}
