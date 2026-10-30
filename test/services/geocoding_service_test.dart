import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as path;
import 'package:fueltrack/services/geocoding_service.dart';
import 'package:fueltrack/services/geocoding_settings.dart';
import 'package:fueltrack/data/geocoding_settings_store.dart';
import 'package:fueltrack/ui/controllers/location_controller.dart';

import '../support/fake_geocoding_service.dart';
import '../support/fake_location_service.dart';

Matcher failure(GeocodingFailureKind kind) =>
    isA<GeocodingFailure>().having((e) => e.kind, 'kind', kind);

class SpyClient extends http.BaseClient {
  SpyClient(this.inner);
  final http.Client inner;
  int closes = 0;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      inner.send(request);
  @override
  void close() {
    closes++;
    inner.close();
  }
}

void main() {
  HttpGeocodingService service(
    http.Client client, {
    Duration timeout = const Duration(seconds: 1),
    GeocodingRequestPolicy? policy,
    GeocodingCache? cache,
    GeocodingSettingsStore? store,
  }) => HttpGeocodingService(
    clientFactory: () => client,
    store: store,
    timeout: timeout,
    policy: policy ?? GeocodingRequestPolicy(interval: Duration.zero),
    cache: cache ?? GeocodingCache(),
  );

  test('HTTPS, współrzędne, język, identyfikacja aplikacji, limit i zamknięcie klienta', () async {
    final client = SpyClient(
      MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.scheme, 'https');
        expect(request.url.host, 'photon.komoot.io');
        expect(request.url.path, '/reverse');
        expect(request.url.queryParameters, {
          'lat': '52.2297',
          'lon': '21.0122',
          'limit': '1',
          'radius': '0.1',
        });
        expect(request.headers['User-Agent'], contains('FuelTrack/'));
        // Lokalna nazwa z OSM; publiczny serwer nie wspiera dowolnego lang.
        expect(request.headers.containsKey('Accept-Language'), isFalse);
        expect(request.followRedirects, isFalse);
        return http.Response(geocodingJson, 200);
      }),
    );
    final api = service(client);
    expect((await api.reverse(52.2297, 21.0122)).address, geocodingAddress);
    expect(client.closes, 1);
    api.dispose();
  });

  final parser = const PhotonProvider();
  for (final properties in [
    {'city': 'Łódź'},
    {'street': 'Długa'},
    {'locality': 'Wieś', 'postcode': '12-345'},
  ]) {
    test('Niepełny, ale użyteczny adres: $properties', () {
      final address = parser.parseAddress({
        'features': [
          {'properties': properties},
        ],
      });
      expect(address, isNot(contains('null')));
      expect(address, isNotEmpty);
    });
  }
  for (final body in [
    '{}',
    '{"features":{}}',
    '{"features":[{}]}',
    '{"features":[{"properties":{"street":12}}]}',
    'nie JSON',
  ]) {
    test('Nieprawidłowa odpowiedź: $body', () async {
      final api = service(MockClient((_) async => http.Response(body, 200)));
      await expectLater(
        api.reverse(1, 2),
        throwsA(failure(GeocodingFailureKind.invalidResponse)),
      );
      api.dispose();
    });
  }
  for (final body in [
    '{"features":[]}',
    '{"features":[{"properties":{"country":"Polska","name":"Stacja"}}]}',
  ]) {
    test('Brak adresu nie staje się nazwą stacji ani kraju', () async {
      final api = service(MockClient((_) async => http.Response(body, 200)));
      await expectLater(
        api.reverse(1, 2),
        throwsA(failure(GeocodingFailureKind.noAddress)),
      );
      api.dispose();
    });
  }
  for (final status in [204, 400, 403, 404, 429, 500, 503, 302]) {
    test('HTTP $status bez automatycznych ponowień', () async {
      var calls = 0;
      final api = service(
        MockClient((_) async {
          calls++;
          return http.Response('', status, headers: {'retry-after': '2'});
        }),
      );
      final kind = switch (status) {
        204 || 404 => GeocodingFailureKind.noAddress,
        429 => GeocodingFailureKind.rateLimited,
        400 || 403 => GeocodingFailureKind.badRequest,
        _ => GeocodingFailureKind.server,
      };
      await expectLater(api.reverse(1, 2), throwsA(failure(kind)));
      expect(calls, 1);
      api.dispose();
    });
  }
  test(
    'Brak internetu zachowuje czytelny typ błędu i zamyka klienta',
    () async {
      final client = SpyClient(
        MockClient((_) async => throw const SocketException('offline')),
      );
      final api = service(client);
      await expectLater(
        api.reverse(1, 2),
        throwsA(failure(GeocodingFailureKind.offline)),
      );
      expect(client.closes, 1);
    },
  );
  test('Timeout obejmuje odpowiedź, anuluje i zamyka klienta; późny wynik nie trafia do cache', () async {
    final delayed = Completer<http.Response>();
    final cache = GeocodingCache();
    final client = SpyClient(MockClient((_) => delayed.future));
    final api = service(
      client,
      timeout: const Duration(milliseconds: 30),
      cache: cache,
    );
    await expectLater(
      api.reverse(1, 2),
      throwsA(failure(GeocodingFailureKind.timeout)),
    );
    delayed.complete(http.Response(geocodingJson, 200));
    await Future<void>.delayed(Duration.zero);
    expect(client.closes, greaterThanOrEqualTo(1));
    expect(cache.length, 0);
  });
  test(
    'Anulowanie, blokada równoległych zapytań i brak późnego wyniku',
    () async {
      final delayed = Completer<http.Response>();
      final entered = Completer<void>();
      final api = service(
        MockClient((_) {
          entered.complete();
          return delayed.future;
        }),
      );
      final pending = api.reverse(1, 2);
      final expectation = expectLater(
        pending,
        throwsA(failure(GeocodingFailureKind.cancelled)),
      );
      await entered.future;
      await expectLater(
        api.reverse(1, 2),
        throwsA(failure(GeocodingFailureKind.busy)),
      );
      await api.cancel();
      await expectation;
      delayed.complete(http.Response(geocodingJson, 200));
      api.dispose();
      await expectLater(
        api.reverse(1, 2),
        throwsA(failure(GeocodingFailureKind.cancelled)),
      );
    },
  );
  test('Timeout obejmuje również urwany strumień treści po HTTP 200', () async {
    final body = StreamController<List<int>>();
    final client = SpyClient(
      MockClient.streaming((request, input) async {
        await input.drain<void>();
        body.add(utf8.encode('{"features":'));
        return http.StreamedResponse(body.stream, 200);
      }),
    );
    final api = service(client, timeout: const Duration(milliseconds: 30));
    await expectLater(
      api.reverse(1, 2),
      throwsA(failure(GeocodingFailureKind.timeout)),
    );
    expect(client.closes, greaterThanOrEqualTo(1));
    await body.close();
    api.dispose();
  });
  test(
    'Retry-After jako data HTTP jest respektowane bez wysyłania zapytań',
    () {
      var now = DateTime.utc(2026, 10, 29, 12);
      final policy = GeocodingRequestPolicy(now: () => now);
      policy.retryAfter(HttpDate.format(now.add(const Duration(minutes: 5))));
      expect(policy.start, throwsA(failure(GeocodingFailureKind.rateLimited)));
      now = now.add(const Duration(minutes: 6));
      expect(policy.start, returnsNormally);
    },
  );
  test('Cache jest ograniczony, odnawiany przez LRU i wygasa', () {
    var now = DateTime.utc(2026);
    final cache = GeocodingCache(
      capacity: 2,
      ttl: const Duration(hours: 1),
      now: () => now,
    );
    cache.put('a', 'A');
    cache.put('b', 'B');
    expect(cache.get('a'), 'A');
    cache.put('c', 'C');
    expect(cache.length, 2);
    expect(cache.get('b'), isNull);
    now = now.add(const Duration(hours: 2));
    expect(cache.get('a'), isNull);
  });
  test('Cache i wspólny limit dla różnych instancji, także po HTTP 429 Retry-After', () async {
    var now = DateTime.utc(2026);
    var calls = 0;
    final policy = GeocodingRequestPolicy(now: () => now);
    final cache = GeocodingCache();
    final client = MockClient((_) async {
      calls++;
      return calls == 1
          ? http.Response(geocodingJson, 200)
          : http.Response('', 429, headers: {'retry-after': '60'});
    });
    final a = service(client, policy: policy, cache: cache);
    final b = service(client, policy: policy, cache: cache);
    await a.reverse(1, 2);
    expect((await b.reverse(1, 2)).fromCache, isTrue);
    await expectLater(
      b.reverse(3, 4),
      throwsA(failure(GeocodingFailureKind.rateLimited)),
    );
    expect(calls, 1);
    now = now.add(const Duration(seconds: 2));
    await expectLater(
      b.reverse(3, 4),
      throwsA(failure(GeocodingFailureKind.rateLimited)),
    );
    now = now.add(const Duration(seconds: 10));
    await expectLater(
      a.reverse(5, 6),
      throwsA(failure(GeocodingFailureKind.rateLimited)),
    );
    expect(calls, 2);
  });
  test('Zmiana serwera bez aktualizacji nie używa cache poprzedniego dostawcy; można wyłączyć HTTP', () async {
    final hosts = <String>[];
    final api = service(
      MockClient((request) async {
        hosts.add(request.url.host);
        return http.Response(geocodingJson, 200);
      }),
    );
    await api.reverse(1, 2);
    await api.configure(
      GeocodingSettings(endpoint: Uri.parse('https://demo.example/reverse')),
    );
    await api.reverse(1, 2);
    expect(hosts, ['photon.komoot.io', 'demo.example']);
    await api.configure(GeocodingSettings(enabled: false));
    await expectLater(
      api.reverse(1, 2),
      throwsA(failure(GeocodingFailureKind.disabled)),
    );
    expect(hosts.length, 2);
  });
  test('Bardzo długa odpowiedź i adres są odrzucane', () async {
    for (final body in [
      'x' * 65537,
      jsonEncode({
        'features': [
          {
            'properties': {'street': 'x' * 501},
          },
        ],
      }),
    ]) {
      final api = service(MockClient((_) async => http.Response(body, 200)));
      await expectLater(
        api.reverse(1, 2),
        throwsA(failure(GeocodingFailureKind.invalidResponse)),
      );
    }
  });
  test('Niepoprawne współrzędne nie wysyłają HTTP', () async {
    final api = service(
      MockClient((_) async => throw StateError('Nie wolno wysłać')),
    );
    await expectLater(api.reverse(double.nan, 2), throwsArgumentError);
    await expectLater(api.reverse(91, 2), throwsArgumentError);
    await expectLater(api.reverse(1, -181), throwsArgumentError);
  });
  test('Ustawienia wymagają HTTPS; publiczny Nominatim nie jest ukrytym zamiennikiem Photon', () {
    for (final uri in [
      'http://example.org/reverse',
      'https://user:pass@example.org/reverse',
      'https://example.org/reverse?key=1',
      'https://nominatim.openstreetmap.org/reverse',
    ]) {
      expect(
        () => GeocodingSettings(endpoint: Uri.parse(uri)),
        throwsArgumentError,
      );
    }
  });
  test('Ustawienia plikowe przetrwają ponowne otwarcie i drugi zapis; błąd nie przełącza serwera po cichu', () async {
    final directory = await Directory.systemTemp.createTemp(
      'fueltrack-settings-test-',
    );
    final file = File('${directory.path}/geocoding.json');
    try {
      final store = FileGeocodingSettingsStore(file: () async => file);
      expect((await store.read()).endpoint.host, 'photon.komoot.io');
      await store.write(
        GeocodingSettings(endpoint: Uri.parse('https://demo.example/reverse')),
      );
      await store.write(GeocodingSettings(enabled: false));
      expect(
        (await FileGeocodingSettingsStore(
          file: () async => file,
        ).read()).enabled,
        isFalse,
      );
      await file.writeAsString('{broken');
      final api = service(
        MockClient((_) async => throw StateError('Nie wolno wysłać')),
        store: store,
      );
      await expectLater(
        api.reverse(1, 2),
        throwsA(failure(GeocodingFailureKind.configuration)),
      );
    } finally {
      final resolved = await directory.resolveSymbolicLinks();
      expect(
        path.dirname(resolved),
        await Directory.systemTemp.resolveSymbolicLinks(),
      );
      expect(path.basename(resolved), startsWith('fueltrack-settings-test-'));
      await Directory(resolved).delete(recursive: true);
    }
  });

  group('Spójność stanu lokalizacji', () {
    late FakeGeocodingService api;
    late LocationController controller;
    setUp(() {
      api = FakeGeocodingService();
      controller = LocationController(
        FakeLocationService(),
        latitude: 50,
        longitude: 19,
        address: 'Poprzedni adres',
        geocodingService: api,
      );
    });
    tearDown(() => controller.dispose());
    test(
      'Pobranie na żądanie, błąd i ponowienie zachowują GPS i stary adres',
      () async {
        expect(api.calls, 0);
        api.error = const GeocodingFailure(GeocodingFailureKind.offline);
        await controller.fetchAddress();
        expect(controller.address, 'Poprzedni adres');
        expect(controller.fix!.latitude, 50);
        api.error = null;
        await controller.fetchAddress();
        expect(controller.address, geocodingAddress);
      },
    );
    for (final operation in ['manual', 'GPS', 'remove', 'cancel', 'dispose']) {
      test('Spóźniona odpowiedź nie nadpisuje danych: $operation', () async {
        api.gate = Completer<GeocodingResult>();
        final pending = controller.fetchAddress();
        controller.fetchAddress();
        expect(api.calls, 1);
        switch (operation) {
          case 'manual':
            controller.setAddress('Mój adres');
          case 'GPS':
            await controller.fetch();
          case 'remove':
            controller.remove();
          case 'cancel':
            await controller.cancel();
          case 'dispose':
            controller.dispose();
        }
        api.gate!.complete(api.result);
        await pending;
        expect(
          controller.address,
          operation == 'manual'
              ? 'Mój adres'
              : operation == 'GPS' || operation == 'remove'
              ? null
              : 'Poprzedni adres',
        );
        // tearDown nie powinien ponownie dispose tej samej instancji.
        if (operation == 'dispose') {
          controller = LocationController(
            FakeLocationService(),
            geocodingService: FakeGeocodingService(),
          );
        }
      });
    }
  });
}
