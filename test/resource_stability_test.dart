import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:fueltrack/data/app_database.dart';
import 'package:fueltrack/data/refueling_repository.dart';
import 'package:fueltrack/models/refueling.dart';
import 'package:fueltrack/services/geocoding_service.dart';
import 'package:fueltrack/ui/controllers/refueling_controller.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fixtures/refueling_records.dart';

class GatedRepository extends RefuelingRepository {
  GatedRepository()
    : super(
        AppDatabase(
          factory: databaseFactoryFfi,
          databasePath: inMemoryDatabasePath,
        ),
      ); // nadpisane operacje nie otwierają bazy
  final rows = <Refueling>[refuelingRecord(id: 1)];
  Completer<List<Refueling>>? gate;
  Completer<void>? writeGate;
  int reads = 0, writes = 0;
  @override
  Future<List<Refueling>> getAll() async {
    reads++;
    return gate == null ? [...rows] : await gate!.future;
  }

  @override
  Future<Refueling> create(Refueling record) async {
    writes++;
    if (writeGate != null) await writeGate!.future;
    final saved = record.withId(2);
    rows.add(saved);
    return saved;
  }
}

void main() {
  Refueling newEntry() => refuelingRecord(
    refueledAtUtc: DateTime.utc(2026, 10, 30, 12),
    odometerKm: 130000,
  );
  test('Udany zapis usuwa wcześniejszy błąd zakończonego odczytu', () async {
    final repository = GatedRepository();
    final controller = RefuelingController(repository);
    await controller.load();
    repository.gate = Completer<List<Refueling>>();
    repository.writeGate = Completer<void>();
    final reading = controller.load();
    final saving = controller.add(newEntry());
    repository.gate!.completeError(StateError('Odczyt przed końcem zapisu'));
    await reading;
    repository.writeGate!.complete();
    await saving;
    expect(controller.error, isNull);
    expect(controller.entries.length, 2);
    controller.dispose();
  });
  test('Zapis rozpoczęty przed dispose kończy się w repozytorium bez przebudowy zamkniętego stanu', () async {
    final repository = GatedRepository();
    final controller = RefuelingController(repository);
    await controller.load();
    final original = controller.statistics;
    repository.writeGate = Completer<void>();
    final saving = controller.add(newEntry());
    await Future<void>.delayed(Duration.zero);
    controller.dispose();
    repository.writeGate!.complete();
    await saving;
    expect(repository.rows.length, 2);
    expect(identical(original, controller.statistics), isTrue);
  });
  test(
    'Błąd odłączania HTTP nie blokuje następnej próby ani nie maskuje timeout',
    () async {
      final body = StreamController<List<int>>(
        onCancel: () => throw StateError('Błąd zamykania strumienia'),
      );
      var attempts = 0;
      final api = HttpGeocodingService(
        timeout: const Duration(milliseconds: 40),
        cache: GeocodingCache(),
        policy: GeocodingRequestPolicy(interval: Duration.zero),
        clientFactory: () => ++attempts == 1
            ? MockClient.streaming((request, input) async {
                await input.drain<void>();
                return http.StreamedResponse(body.stream, 200);
              })
            : MockClient((_) async => http.Response('', 400)),
      );
      try {
        await expectLater(
          api.reverse(1, 2),
          throwsA(
            isA<GeocodingFailure>().having(
              (e) => e.kind,
              'kind',
              GeocodingFailureKind.timeout,
            ),
          ),
        );
        await expectLater(
          api.reverse(1, 2),
          throwsA(
            isA<GeocodingFailure>().having(
              (e) => e.kind,
              'kind',
              GeocodingFailureKind.badRequest,
            ),
          ),
        );
        expect(attempts, 2);
      } finally {
        await body.close();
        api.dispose();
      }
    },
  );
  test('Spóźniony odczyt nie zastępuje nowszego wyniku zapisu', () async {
    final repository = GatedRepository();
    final controller = RefuelingController(repository);
    await controller.load();
    final before = [...repository.rows];
    repository.gate = Completer<List<Refueling>>();
    final reading = controller.load();
    await controller.add(newEntry());
    repository.gate!.complete(before);
    await reading;
    expect(controller.entries.length, 2);
    expect(controller.statistics.totals.count, 2);
    controller.dispose();
  });
  test('Spóźniony błąd odczytu nie zasłania udanego zapisu', () async {
    final repository = GatedRepository();
    final controller = RefuelingController(repository);
    await controller.load();
    repository.gate = Completer<List<Refueling>>();
    final reading = controller.load();
    await controller.add(newEntry());
    repository.gate!.completeError(StateError('Błąd nieaktualnego odczytu'));
    await reading;
    expect(controller.error, isNull);
    expect(controller.entries.length, 2);
    controller.dispose();
  });
  test(
    'Odczyt po dispose nie zatrzymuje danych ani nie liczy statystyk',
    () async {
      final repository = GatedRepository()..gate = Completer<List<Refueling>>();
      final controller = RefuelingController(repository);
      final original = controller.statistics;
      final reading = controller.load();
      controller.dispose();
      repository.gate!.complete([...repository.rows]);
      await reading;
      expect(controller.entries, isEmpty);
      expect(identical(controller.statistics, original), isTrue);
    },
  );
  test('Nie rozpoczynamy zapisu po dispose', () async {
    final repository = GatedRepository();
    final controller = RefuelingController(repository);
    controller.dispose();
    await expectLater(controller.add(newEntry()), throwsStateError);
    expect(repository.writes, 0);
    expect(repository.reads, 0);
  });
  test('Powtórne load z listenera współdzieli jedną operację', () async {
    final repository = GatedRepository()..gate = Completer<List<Refueling>>();
    final controller = RefuelingController(repository);
    Future<void>? repeated;
    var invoked = false;
    controller.addListener(() {
      if (!invoked) {
        invoked = true;
        repeated = controller.load();
      }
    });
    final original = controller.load();
    await Future<void>.delayed(Duration.zero);
    expect(repository.reads, 1);
    expect(identical(original, repeated), isTrue);
    repository.gate!.complete([...repository.rows]);
    await original;
    controller.dispose();
  });
  test('Niezmienna migawka współdzieli wyniki miesięcy i paliwa bez ponownych zapytań', () async {
    final repository = GatedRepository();
    final controller = RefuelingController(repository);
    await controller.load();
    final statistics = controller.statistics;
    final monthly = statistics.monthlyTotals(year: 2026, month: 10);
    final fuel = statistics.measurementForFuel(repository.rows.first.fuelType);
    for (var i = 0; i < 50; i++) {
      expect(identical(statistics, controller.statistics), isTrue);
      expect(
        identical(monthly, statistics.monthlyTotals(year: 2026, month: 10)),
        isTrue,
      );
      expect(
        identical(
          fuel,
          statistics.measurementForFuel(repository.rows.first.fuelType),
        ),
        isTrue,
      );
    }
    expect(repository.reads, 1);
    await controller.add(newEntry());
    expect(identical(statistics, controller.statistics), isFalse);
    expect(controller.statistics.totals.count, 2);
    expect(repository.reads, 1);
    controller.dispose();
  });
  for (final cancel in [false, true]) {
    test(
      'HTTP ${cancel ? 'anulowanie' : 'timeout'} odłącza strumień nawet gdy klient-atrapa nie obsługuje abort',
      () async {
        final listening = Completer<void>();
        var cancelled = 0;
        final body = StreamController<List<int>>(
          onListen: () => listening.complete(),
          onCancel: () {
            cancelled++;
          },
        );
        final api = HttpGeocodingService(
          clientFactory: () => MockClient.streaming((request, input) async {
            await input.drain<void>();
            body.add(utf8.encode('{"features":'));
            return http.StreamedResponse(body.stream, 200);
          }),
          cache: GeocodingCache(),
          policy: GeocodingRequestPolicy(interval: Duration.zero),
          timeout: cancel
              ? const Duration(seconds: 2)
              : const Duration(milliseconds: 40),
        );
        try {
          final operation = api.reverse(1, 2);
          final expectation = expectLater(
            operation,
            throwsA(
              isA<GeocodingFailure>().having(
                (e) => e.kind,
                'kind',
                cancel
                    ? GeocodingFailureKind.cancelled
                    : GeocodingFailureKind.timeout,
              ),
            ),
          );
          await listening.future;
          if (cancel) await api.cancel();
          await expectation;
          expect(body.hasListener, isFalse);
          expect(cancelled, 1);
        } finally {
          await body.close();
          api.dispose();
        }
      },
    );
  }
}
