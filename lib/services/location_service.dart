// tutaj pobieramy pozycję telefonu i sprawdzamy zgodę na jej odczyt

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
  // każdy problem z pomiarem ma własny komunikat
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

// wynik zawiera współrzędne i informacje o dokładności pomiaru
class LocationFix {
  LocationFix({
    required this.latitude,
    required this.longitude,
    this.accuracyMeters,
    this.approximate = false,
    this.measuredAt,
  }) {
    // odrzucamy wartości które nie mogą oznaczać pozycji na mapie
    if (!latitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        !longitude.isFinite ||
        longitude < -180 ||
        longitude > 180) {
      throw ArgumentError('Niepoprawne współrzędne.');
    }
    // znana dokładność musi być skończona i wynosić co najmniej zero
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
  // przy słabej dokładności pytamy użytkownika czy użyć pomiaru
  bool get requiresConfirmation =>
      // pytamy też gdy nie da się ustalić dokładności albo błąd przekracza sto metrów
      approximate || accuracyMeters == null || accuracyMeters! > 100;
}

// aplikacja korzysta z tego zestawu funkcji również z testową usługą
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

  // sprawdza ustawienia i pozwolenia a potem czeka na pierwszy pomiar pozycji, komunikacja
  @override
  Future<LocationFix> fetch() async {
    // w danej chwili obsługujemy tylko jedną próbę pomiaru
    if (_active != null) throw const LocationFailure(LocationFailureKind.busy);
    final request = _LocationRequest();
    _active = request;
    try {
      // najpierw sprawdzamy czy lokalizacja telefonu jest włączona
      if (!await request.wait(_platform.isLocationServiceEnabled)) {
        throw const LocationFailure(LocationFailureKind.disabled);
      }
      // odczytujemy zgodę zapisaną w systemie
      var permission = await request.wait(_platform.checkPermission);
      if (permission == LocationPermission.denied) {
        // przy zwykłej odmowie możemy jeszcze poprosić system o pokazanie pytania
        permission = await request.wait(_platform.requestPermission);
      }
      if (permission == LocationPermission.deniedForever) {
        // trwałą odmowę można zmienić w ustawieniach aplikacji
        throw const LocationFailure(LocationFailureKind.deniedForever);
      }
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        // bez zgody nie zaczynamy odczytu pozycji
        throw const LocationFailure(LocationFailureKind.denied);
      }
      LocationAccuracyStatus? accuracy;
      try {
        // sprawdzamy czy użytkownik udostępnił tylko pozycję przybliżoną
        accuracy = await request.wait(_platform.getLocationAccuracy);
      } on UnsupportedError {
        // można pobrać pozycję bez tej informacji o dokładności
      } on PlatformException {
        // zgodę sprawdzimy jeszcze przy odczycie pozycji
      }
      request.ensureActive();
      final LocationSettings settings;
      // android używa systemowego dostawcy pozycji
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
          // na urządzeniach apple pobieramy pozycję tylko na pierwszym planie
          allowBackgroundLocationUpdates: false,
          showBackgroundLocationIndicator: false,
        );
      } else {
        settings = LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: timeout,
        );
      }
      // wystarczy pierwszy pomiar więc potem odłączamy odczyt
      // robimy to też przy błędzie lub przerwaniu
      final iterator = StreamIterator(
        _platform.getPositionStream(locationSettings: settings),
      );
      request.iterator = iterator;
      // czekamy maksymalnie tyle ile wynosi ustawiony limit pomiaru
      final available = await request.wait(
        () => iterator.moveNext().timeout(timeout),
      );
      if (!available) {
        throw const LocationFailure(LocationFailureKind.unavailable);
      }
      final position = iterator.current;
      // porównujemy czas pomiaru z aktualną godziną
      final age = DateTime.now().difference(position.timestamp);
      // odrzucamy wynik starszy niż dwie minuty albo za daleko w przyszłości
      if (age > const Duration(minutes: 2) ||
          age < const Duration(seconds: -30)) {
        throw const LocationFailure(LocationFailureKind.stale);
      }
      return LocationFix(
        latitude: position.latitude,
        longitude: position.longitude,
        // błędna liczba dokładności staje się brakiem tej informacji
        accuracyMeters: position.accuracy.isFinite && position.accuracy > 0
            ? position.accuracy
            : null,
        // zapisujemy czy system udostępnił tylko przybliżoną lokalizację
        approximate: accuracy == LocationAccuracyStatus.reduced,
        measuredAt: position.timestamp,
      );
    } on LocationFailure {
      rethrow;
    } on TimeoutException {
      // błąd systemu tłumaczymy na komunikat o przekroczonym czasie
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
      // przy wychodzeniu kończymy odczyt niezależnie od wyniku
      request.cancel();
      await request.iterator?.cancel();
      // zwalniamy miejsce na kolejny pomiar jeśli to wciąż ta sama próba
      if (identical(_active, request)) _active = null;
    }
  }

  // przerywa trwające pobieranie pozycji
  @override
  Future<void> cancel() async {
    final request = _active;
    if (request == null) return;
    request.cancel();
    await request.iterator?.cancel();
  }

  // otwiera ustawienia uprawnień aplikacji
  @override
  Future<bool> openAppSettings() => _platform.openAppSettings();
  // otwiera ustawienia lokalizacji telefonu
  @override
  Future<bool> openLocationSettings() => _platform.openLocationSettings();
}

// ten obiekt zbiera informacje potrzebne do przerwania jednego pomiaru
class _LocationRequest {
  final _cancelled = Completer<void>();
  StreamIterator<Position>? iterator;
  // sprawdza czy pomiar nie został anulowany
  void ensureActive() {
    if (_cancelled.isCompleted) {
      throw const LocationFailure(LocationFailureKind.cancelled);
    }
  }

  // daje sygnał do przerwania pomiaru
  void cancel() {
    if (!_cancelled.isCompleted) _cancelled.complete();
  }

  // czeka na wynik czynności albo anulowanie pomiaru
  Future<T> wait<T>(Future<T> Function() action) {
    ensureActive();
    // kończymy czekanie gdy jako pierwsza odezwie się czynność albo anulowanie
    return Future.any<T>([
      action(),
      _cancelled.future.then<T>(
        (_) => throw const LocationFailure(LocationFailureKind.cancelled),
      ),
    ]);
  }
}
