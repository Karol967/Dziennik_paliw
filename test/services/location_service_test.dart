import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:fueltrack/services/location_service.dart';
import 'package:fueltrack/ui/controllers/location_controller.dart';

import '../support/fake_location_service.dart';

Position position({
  double latitude = 52.2297,
  double longitude = 21.0122,
  double accuracy = 5,
  DateTime? timestamp,
}) => Position(
  latitude: latitude,
  longitude: longitude,
  timestamp: timestamp ?? DateTime.now(),
  accuracy: accuracy,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
);

class FakePlatform extends GeolocatorPlatform {
  bool enabled = true;
  bool emit = true;
  LocationPermission permission = LocationPermission.whileInUse;
  LocationPermission requested = LocationPermission.whileInUse;
  LocationAccuracyStatus precision = LocationAccuracyStatus.precise;
  Position? fix;
  Object? streamError;
  Completer<LocationPermission>? permissionGate;
  int checks = 0, requests = 0, reads = 0, stopped = 0;
  LocationSettings? settings;
  final List<StreamController<Position>> controllers = [];
  @override
  Future<bool> isLocationServiceEnabled() async => enabled;
  @override
  Future<LocationPermission> checkPermission() async {
    checks++;
    return permission;
  }

  @override
  Future<LocationPermission> requestPermission() async {
    requests++;
    return permissionGate == null ? requested : permissionGate!.future;
  }

  @override
  Future<LocationAccuracyStatus> getLocationAccuracy() async => precision;
  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) {
    reads++;
    settings = locationSettings;
    final controller = StreamController<Position>(
      onCancel: () {
        stopped++;
      },
    );
    controllers.add(controller);
    controller.onListen = () => scheduleMicrotask(() {
      if (streamError != null) {
        controller.addError(streamError!);
      } else if (emit) {
        controller.add(fix ?? position());
      }
    });
    return controller.stream;
  }

  @override
  Future<bool> openAppSettings() async => true;
  @override
  Future<bool> openLocationSettings() async => true;
  Future<void> dispose() async {
    for (final controller in controllers) {
      await controller.close();
    }
  }
}

Matcher failure(LocationFailureKind kind) =>
    isA<LocationFailure>().having((e) => e.kind, 'kind', kind);

void main() {
  late FakePlatform platform;
  late GeolocatorLocationService service;
  setUp(() {
    platform = FakePlatform();
    service = GeolocatorLocationService(
      platform: platform,
      timeout: const Duration(milliseconds: 30),
    );
  });
  tearDown(() async {
    await service.cancel();
    await platform.dispose();
    debugDefaultTargetPlatformOverride = null;
  });

  test('Nie wykonuje pomiarów przy tworzeniu; żądanie kończy się jedną świeżą pozycją i zamknięciem', () async {
    expect(platform.checks, 0);
    expect(platform.reads, 0);
    final result = await service.fetch();
    expect(result.latitude, 52.2297);
    expect(result.longitude, 21.0122);
    expect(result.accuracyMeters, 5);
    expect(result.requiresConfirmation, isFalse);
    expect(platform.requests, 0);
    expect(platform.reads, 1);
    expect(platform.stopped, 1);
    expect(platform.settings!.accuracy, LocationAccuracy.high);
  });

  test(
    'Pierwsze uprawnienie jest żądane tylko po naciśnięciu przycisku',
    () async {
      platform.permission = LocationPermission.denied;
      await service.fetch();
      expect(platform.requests, 1);
      expect(platform.reads, 1);
    },
  );
  for (final denied in [
    LocationPermission.denied,
    LocationPermission.deniedForever,
  ]) {
    test('Odmowa $denied nie uruchamia GPS', () async {
      platform.permission = LocationPermission.denied;
      platform.requested = denied;
      await expectLater(
        service.fetch(),
        throwsA(
          failure(
            denied == LocationPermission.denied
                ? LocationFailureKind.denied
                : LocationFailureKind.deniedForever,
          ),
        ),
      );
      expect(platform.reads, 0);
    });
  }
  test('Wyłączona lokalizacja jest rozpoznawana przed uprawnieniami', () async {
    platform.enabled = false;
    await expectLater(
      service.fetch(),
      throwsA(failure(LocationFailureKind.disabled)),
    );
    expect(platform.checks, 0);
    expect(platform.reads, 0);
  });
  test('Timeout zatrzymuje subskrypcję i umożliwia ponowny odczyt', () async {
    platform.emit = false;
    await expectLater(
      service.fetch(),
      throwsA(failure(LocationFailureKind.timeout)),
    );
    expect(platform.stopped, 1);
    platform.emit = true;
    await service.fetch();
    expect(platform.stopped, 2);
  });
  test('Błąd odczytu zatrzymuje subskrypcję', () async {
    platform.streamError = StateError('Błąd urządzenia');
    await expectLater(
      service.fetch(),
      throwsA(failure(LocationFailureKind.unavailable)),
    );
    expect(platform.stopped, 1);
  });
  test(
    'Wyłączenie usług w trakcie odczytu daje odpowiedni komunikat',
    () async {
      platform.streamError = const LocationServiceDisabledException();
      await expectLater(
        service.fetch(),
        throwsA(failure(LocationFailureKind.disabled)),
      );
    },
  );
  test('Anulowanie podczas pytania o uprawnienie nie uruchamia GPS po późniejszej zgodzie', () async {
    platform.permission = LocationPermission.denied;
    platform.permissionGate = Completer<LocationPermission>();
    final request = service.fetch();
    final checked = expectLater(
      request,
      throwsA(failure(LocationFailureKind.cancelled)),
    );
    await Future<void>.delayed(Duration.zero);
    await service.cancel();
    await checked;
    platform.permissionGate!.complete(LocationPermission.whileInUse);
    await Future<void>.delayed(Duration.zero);
    expect(platform.reads, 0);
  });
  test('Anulowanie podczas pomiaru i blokada równoległych żądań', () async {
    platform.emit = false;
    final request = service.fetch();
    final checked = expectLater(
      request,
      throwsA(failure(LocationFailureKind.cancelled)),
    );
    await expectLater(
      service.fetch(),
      throwsA(failure(LocationFailureKind.busy)),
    );
    await Future<void>.delayed(Duration.zero);
    await service.cancel();
    await checked;
    expect(platform.reads, 1);
    expect(platform.stopped, 1);
  });
  test('Przybliżone uprawnienie wymaga potwierdzenia, nawet przy małym promieniu raportowanym przez telefon', () async {
    platform.precision = LocationAccuracyStatus.reduced;
    final result = await service.fetch();
    expect(result.approximate, isTrue);
    expect(result.requiresConfirmation, isTrue);
  });
  test('Brak dokładności i duży promień nie są prezentowane jako dokładna lokalizacja stacji', () async {
    platform.fix = position(accuracy: 0);
    final unknown = await service.fetch();
    expect(unknown.accuracyMeters, isNull);
    expect(unknown.requiresConfirmation, isTrue);
    platform.fix = position(accuracy: 500);
    expect((await service.fetch()).requiresConfirmation, isTrue);
  });
  test('Nieaktualna lub niepoprawna pozycja jest odrzucana', () async {
    platform.fix = position(
      timestamp: DateTime.now().subtract(const Duration(minutes: 10)),
    );
    await expectLater(
      service.fetch(),
      throwsA(failure(LocationFailureKind.stale)),
    );
    platform.fix = position(latitude: double.nan);
    await expectLater(
      service.fetch(),
      throwsA(failure(LocationFailureKind.unavailable)),
    );
  });
  test('iOS nie włącza pracy lokalizacji w tle', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await service.fetch();
    expect(
      (platform.settings as AppleSettings).allowBackgroundLocationUpdates,
      isFalse,
    );
  });
  test('Android korzysta z systemowego dostawcy bez uruchamiania usługi pierwszoplanowej', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await service.fetch();
    final settings = platform.settings as AndroidSettings;
    expect(settings.forceLocationManager, isTrue);
    expect(settings.foregroundNotificationConfig, isNull);
  });

  group('Kontroler formularza', () {
    late FakeLocationService fake;
    late LocationController controller;
    setUp(() {
      fake = FakeLocationService();
      controller = LocationController(
        fake,
        latitude: 50,
        longitude: 20,
        address: 'Poprzedni adres',
      );
    });
    tearDown(() {
      controller.dispose();
    });
    test('Odczyt na żądanie i ponowny pomiar aktualizują lokalizację oraz usuwają nieaktualny adres', () async {
      expect(fake.calls, 0);
      await controller.fetch();
      expect(controller.fix!.latitude, 52.2297);
      expect(controller.address, isNull);
      fake.result = LocationFix(
        latitude: 51,
        longitude: 19,
        accuracyMeters: 10,
      );
      await controller.fetch();
      expect(controller.fix!.latitude, 51);
      expect(fake.calls, 2);
    });
    for (final kind in [
      LocationFailureKind.denied,
      LocationFailureKind.deniedForever,
      LocationFailureKind.disabled,
      LocationFailureKind.timeout,
      LocationFailureKind.unavailable,
    ]) {
      test('Błąd $kind nie zastępuje poprawnej lokalizacji', () async {
        fake.error = LocationFailure(kind);
        await controller.fetch();
        expect(controller.fix!.latitude, 50);
        expect(controller.address, 'Poprzedni adres');
        expect(controller.failure, kind);
        expect(controller.loading, isFalse);
      });
    }
    test('Słaby pomiar czeka na decyzję; odrzucenie zachowuje poprzednią lokalizację', () async {
      fake.result = LocationFix(
        latitude: 51,
        longitude: 19,
        accuracyMeters: 1000,
        approximate: true,
      );
      await controller.fetch();
      expect(controller.fix!.latitude, 50);
      expect(controller.pendingFix, isNotNull);
      controller.discardPending();
      expect(controller.fix!.latitude, 50);
      expect(controller.address, 'Poprzedni adres');
      await controller.fetch();
      controller.acceptPending();
      expect(controller.fix!.latitude, 51);
      expect(controller.address, isNull);
      controller.remove();
      expect(controller.fix, isNull);
      expect(controller.address, isNull);
    });
    test('Wielokrotne kliknięcie, anulowanie i spóźniony wynik nie zmieniają danych', () async {
      fake.gate = Completer<LocationFix>();
      fake.completeOnCancel = false;
      final pending = controller.fetch();
      controller.fetch();
      expect(fake.calls, 1);
      await controller.cancel();
      fake.gate!.complete(fake.result);
      await pending;
      expect(controller.fix!.latitude, 50);
      expect(controller.loading, isFalse);
    });
    test(
      'Ustawienia są otwierane tylko na żądanie i błąd ma komunikat',
      () async {
        await controller.openSettings(location: true);
        await controller.openSettings(location: false);
        expect(fake.locationSettings, 1);
        expect(fake.appSettings, 1);
        expect(fake.calls, 0);
        fake.settingsResult = false;
        await controller.openSettings(location: true);
        expect(controller.message, contains('Otwórz je ręcznie'));
      },
    );
  });
}
