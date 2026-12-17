// tutaj szukamy przybliżonego adresu na podstawie współrzędnych

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'geocoding_settings.dart';

enum GeocodingFailureKind {
  offline,
  timeout,
  badRequest,
  rateLimited,
  server,
  invalidResponse,
  noAddress,
  cancelled,
  busy,
  disabled,
  configuration,
}

class GeocodingFailure implements Exception {
  const GeocodingFailure(this.kind, {this.statusCode});
  final GeocodingFailureKind kind;
  final int? statusCode;
  // z rodzaju błędu dobieramy tekst który zobaczy użytkownik
  String get message => switch (kind) {
    GeocodingFailureKind.offline => 'Nie można połączyć się z serwerem adresów. Sprawdź internet lub zapisz tankowanie bez pobierania adresu.',
    GeocodingFailureKind.timeout =>
      'Przekroczono czas oczekiwania na adres. Możesz spróbować ponownie.',
    GeocodingFailureKind.badRequest =>
      'Serwer odrzucił zapytanie o adres (HTTP $statusCode). Współrzędne pozostają zachowane.',
    GeocodingFailureKind.rateLimited => 'Usługa ogranicza liczbę zapytań. Odczekaj przed kolejną próbą. Nie ponawiamy zapytań automatycznie.',
    GeocodingFailureKind.server =>
      'Usługa adresowa jest chwilowo niedostępna${statusCode == null ? '' : ' (HTTP $statusCode)'}. Spróbuj później.',
    GeocodingFailureKind.invalidResponse => 'Serwer zwrócił nieprawidłową odpowiedź. Dotychczasowa lokalizacja pozostaje zachowana.',
    GeocodingFailureKind.noAddress =>
      'Nie znaleziono adresu dla tej lokalizacji. Możesz wpisać go ręcznie.',
    GeocodingFailureKind.cancelled => 'Pobieranie adresu anulowano.',
    GeocodingFailureKind.busy => 'Trwa już pobieranie adresu.',
    GeocodingFailureKind.disabled => 'Pobieranie adresów online jest wyłączone. Możesz je włączyć w ustawieniach adresu.',
    GeocodingFailureKind.configuration => 'Nie udało się odczytać lub zapisać ustawień adresu. Sprawdź ustawienia usługi.',
  };
}

class GeocodingResult {
  const GeocodingResult(this.address, {this.fromCache = false});
  final String address;
  // formularz może pokazać czy adres był wcześniej zapamiętany
  final bool fromCache;
}

abstract interface class GeocodingService {
  Future<GeocodingResult> reverse(double latitude, double longitude);
  Future<void> cancel();
  Future<GeocodingSettings> settings();
  Future<void> configure(GeocodingSettings settings);
  void dispose();
}

// możemy podmienić dostawcę adresów w jednym miejscu
abstract interface class GeocodingProvider {
  Uri requestUri(Uri endpoint, double latitude, double longitude);
  String parseAddress(Object? json);
}

// ten dostawca zna format zapytań i odpowiedzi serwera photon
class PhotonProvider implements GeocodingProvider {
  const PhotonProvider();
  // składa adres zapytania do serwera z podanych współrzędnych
  @override
  Uri requestUri(Uri endpoint, double latitude, double longitude) =>
      endpoint.replace(
        queryParameters: {
          'lat': latitude.toString(),
          'lon': longitude.toString(),
          // prosimy tylko o jeden wynik z najbliższej okolicy
          'limit': '1',
          'radius': '0.1',
        },
      );
  // składa czytelny adres z danych zwróconych przez serwer
  @override
  String parseAddress(Object? json) {
    // najpierw sprawdzamy ogólną budowę odpowiedzi serwera
    if (json is! Map || json['features'] is! List) {
      throw const FormatException();
    }
    final features = json['features'] as List;
    if (features.isEmpty) {
      throw const GeocodingFailure(GeocodingFailureKind.noAddress);
    }
    // serwer miał zwrócić jeden wynik więc odczytujemy pierwszy
    final feature = features.first;
    if (feature is! Map || feature['properties'] is! Map) {
      throw const FormatException();
    }
    final properties = feature['properties'] as Map;
    // odczytuje pojedynczą część adresu z odpowiedzi
    String? field(String key) {
      final value = properties[key];
      if (value == null) return null;
      if (value is! String) throw const FormatException();
      return value.trim().isEmpty ? null : value.trim();
    }

    final street = field('street');
    // gdy nazwy miasta nie ma szukamy nazwy okolicy w innych polach
    final town =
        field('city') ??
        field('locality') ??
        field('district') ??
        field('county');
    // sam kraj nie wystarczy żeby pokazać adres
    if (street == null && town == null) {
      throw const GeocodingFailure(GeocodingFailureKind.noAddress);
    }
    // składamy ulicę i miejscowość z dostępnych części
    final parts = [
      if (street != null) [street, ?field('housenumber')].join(' '),
      if (town != null) [?field('postcode'), town].join(' '),
      ?field('country'),
    ];
    final address = parts.join(', ');
    // odrzucamy wynik który jest zbyt długi
    if (address.length > 500) throw const FormatException();
    return address;
  }
}

// zapamiętujemy adresy w pamięci żeby ograniczyć zapytania do sieci
class GeocodingCache {
  GeocodingCache({
    // domyślnie trzymamy do sześćdziesięciu czterech adresów i każdy jest ważny przez dobę
    this.capacity = 64,
    this.ttl = const Duration(days: 1),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now {
    if (capacity < 1 || ttl <= Duration.zero) {
      throw ArgumentError('Niepoprawny limit cache.');
    }
  }
  static final shared = GeocodingCache();
  final int capacity;
  final Duration ttl;
  final DateTime Function() _now;
  final _entries = <String, ({String address, DateTime expires})>{};
  int get length => _entries.length;
  // zwraca zapamiętany adres jeśli jest jeszcze aktualny
  String? get(String key) {
    final item = _entries.remove(key);
    // pomijamy brakujący albo przedawniony adres
    if (item == null || !_now().isBefore(item.expires)) return null;
    // użyty adres trafia na koniec kolejki usuwania
    _entries[key] = item;
    return item.address;
  }

  // zapamiętuje adres i usuwa najstarsze wpisy po przekroczeniu limitu
  void put(String key, String address) {
    _entries.remove(key);
    // przy zapisie wyznaczamy kiedy adres straci ważność
    _entries[key] = (address: address, expires: _now().add(ttl));
    while (_entries.length > capacity) {
      _entries.remove(_entries.keys.first);
    }
  }
}

// wyszukiwania w jednej uruchomionej aplikacji używają wspólnego limitu
class GeocodingRequestPolicy {
  GeocodingRequestPolicy({
    this.interval = const Duration(milliseconds: 1100),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;
  static final shared = GeocodingRequestPolicy();
  final Duration interval;
  final DateTime Function() _now;
  DateTime? _next;
  // pilnuje odstępu między zapytaniami do serwera
  void start() {
    // za szybkie ponowienie kończy się błędem jeszcze przed wysłaniem
    if (_next != null && _now().isBefore(_next!)) {
      throw const GeocodingFailure(GeocodingFailureKind.rateLimited);
    }
    _next = _now().add(interval);
  }

  // zapamiętuje kiedy serwer pozwala spróbować ponownie
  void retryAfter(String? value) {
    var until = _now().add(const Duration(minutes: 1));
    // serwer może podać czas czekania w sekundach albo jako datę
    final seconds = int.tryParse(value ?? '');
    if (seconds != null && seconds >= 0) {
      until = seconds > 31536000
          ? DateTime.utc(9999)
          : _now().add(Duration(seconds: seconds));
    } else if (value != null) {
      try {
        until = HttpDate.parse(value);
      } on FormatException {
        // jeśli serwer poda zły czas czekamy minutę
      }
    }
    // wskazówka serwera może wydłużyć bieżącą przerwę
    if (_next == null || until.isAfter(_next!)) _next = until;
  }
}

// ta klasa zarządza połączeniem i używa dostawcy do odczytania adresu
class HttpGeocodingService implements GeocodingService {
  HttpGeocodingService({
    http.Client Function()? clientFactory,
    GeocodingSettingsStore? store,
    this.provider = const PhotonProvider(),
    GeocodingCache? cache,
    GeocodingRequestPolicy? policy,
    this.timeout = const Duration(seconds: 10),
  }) : _clientFactory = clientFactory ?? http.Client.new,
       _store = store ?? MemoryGeocodingSettingsStore(),
       _cache = cache ?? GeocodingCache.shared,
       _policy = policy ?? GeocodingRequestPolicy.shared;
  final http.Client Function() _clientFactory;
  final GeocodingSettingsStore _store;
  final GeocodingProvider provider;
  final GeocodingCache _cache;
  final GeocodingRequestPolicy _policy;
  final Duration timeout;
  _AddressRequest? _active;
  http.Client? _client;
  bool _disposed = false;

  // wczytuje ustawienia wyszukiwania adresów
  @override
  Future<GeocodingSettings> settings() async {
    try {
      // ustawienia mogą pochodzić z pliku lub z pamięci zależnie od tego co przekazano
      return await _store.read();
    } catch (_) {
      throw const GeocodingFailure(GeocodingFailureKind.configuration);
    }
  }

  // zapisuje nowe ustawienia po przerwaniu trwającego wyszukiwania
  @override
  Future<void> configure(GeocodingSettings settings) async {
    await cancel();
    try {
      await _store.write(settings);
    } catch (_) {
      throw const GeocodingFailure(GeocodingFailureKind.configuration);
    }
  }

  // szuka adresu w pamięci a w razie potrzeby wysyła zapytanie do serwera, komunikacja z photonapi
  @override
  Future<GeocodingResult> reverse(double latitude, double longitude) async {
    if (!latitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        !longitude.isFinite ||
        longitude < -180 ||
        longitude > 180) {
      throw ArgumentError('Niepoprawne współrzędne.');
    }
    if (_disposed) throw const GeocodingFailure(GeocodingFailureKind.cancelled);
    // gdy trwa już pobieranie odrzucamy kolejne
    if (_active != null) {
      throw const GeocodingFailure(GeocodingFailureKind.busy);
    }
    final operation = _AddressRequest();
    _active = operation;
    http.Client? client;
    // licznik przerywa wyszukiwanie jeśli zajmuje zbyt dużo czasu
    final timer = Timer(timeout, () {
      operation.stop(GeocodingFailureKind.timeout);
      client?.close();
    });
    try {
      final config = await operation.wait(settings());
      // gdy funkcja jest wyłączona przerywamy przed użyciem sieci
      if (!config.enabled) {
        throw const GeocodingFailure(GeocodingFailureKind.disabled);
      }
      // zapamiętany wynik zależy od dostawcy serwera i współrzędnych
      final key =
          '${provider.runtimeType}|${config.endpoint}|${latitude.toStringAsFixed(6)}|${longitude.toStringAsFixed(6)}';
      final cached = _cache.get(key);
      if (cached != null) return GeocodingResult(cached, fromCache: true);
      // ograniczenie częstotliwości sprawdzamy dopiero przed zapytaniem do sieci
      _policy.start();
      client = _clientFactory();
      _client = client;
      //komunikacja, tworzymy żadanie GET, wysyłamy je do serwera i odbieramy odpowiedź
      final request =
          http.AbortableRequest(
              'GET',
              provider.requestUri(config.endpoint, latitude, longitude),
              // pole pozwala przerwać zapytanie podczas oczekiwania
              abortTrigger: operation.abort.future,
            )
            // zapytanie zostaje na wskazanym serwerze bez podążania za przekierowaniem
            ..followRedirects = false
            ..headers.addAll({
              'User-Agent':
                  'FuelTrack/0.1.0 (pl.edu.fueltrack.fueltrack; student-demo)',
              'Accept': 'application/json',
            });
      final response = await operation.wait(client.send(request));
      // kod 429 mówi że serwer chce ograniczyć liczbę zapytań
      if (response.statusCode == 429) {
        _policy.retryAfter(response.headers['retry-after']);
        throw const GeocodingFailure(
          GeocodingFailureKind.rateLimited,
          statusCode: 429,
        );
      }
      // te kody traktujemy jako brak adresu dla tej pozycji
      if (response.statusCode == 404 || response.statusCode == 204) {
        throw const GeocodingFailure(GeocodingFailureKind.noAddress);
      }
      if (response.statusCode >= 400 && response.statusCode < 500) {
        throw GeocodingFailure(
          GeocodingFailureKind.badRequest,
          statusCode: response.statusCode,
        );
      }
      if (response.statusCode != 200) {
        throw GeocodingFailure(
          GeocodingFailureKind.server,
          statusCode: response.statusCode,
        );
      }
      // dopiero prawidłową odpowiedź wczytujemy i zamieniamy na tekst adresu
      final bytes = await _readBody(response, operation);
      final address = provider.parseAddress(jsonDecode(utf8.decode(bytes)));
      // po anulowaniu adres nie trafi już do pamięci
      operation.ensureActive();
      _cache.put(key, address);
      return GeocodingResult(address);
    } on GeocodingFailure {
      rethrow;
    } on FormatException {
      throw const GeocodingFailure(GeocodingFailureKind.invalidResponse);
    } on TimeoutException {
      throw const GeocodingFailure(GeocodingFailureKind.timeout);
    } on SocketException {
      operation.ensureActive();
      throw const GeocodingFailure(GeocodingFailureKind.offline);
    } on http.ClientException {
      operation.ensureActive();
      throw const GeocodingFailure(GeocodingFailureKind.offline);
    } catch (_) {
      operation.ensureActive();
      throw const GeocodingFailure(GeocodingFailureKind.server);
    } finally {
      // licznik przestaje być potrzebny po zakończeniu próby
      timer.cancel();
      try {
        await operation.body?.cancel();
      } catch (_) {
        // nawet przy błędzie odłączania odpowiedzi zamykamy połączenie
        // użytkownik nadal dostaje pierwotny powód przerwania
      }
      client?.close();
      operation.stop(GeocodingFailureKind.cancelled);
      // zwalniamy bieżącą operację i połączenie żeby możliwe było kolejne wyszukiwanie
      if (identical(_active, operation)) {
        _active = null;
        _client = null;
      }
    }
  }

  // czyta odpowiedź kawałkami i pilnuje jej rozmiaru
  Future<List<int>> _readBody(
    http.StreamedResponse response,
    _AddressRequest operation,
  ) async {
    final iterator = StreamIterator(response.stream);
    operation.body = iterator;
    final bytes = <int>[];
    // czytamy kolejne części aż odpowiedź się skończy lub nastąpi anulowanie
    while (await operation.wait(iterator.moveNext())) {
      final chunk = iterator.current;
      // limit rozmiaru chroni przed wczytaniem zbyt dużej odpowiedzi
      if (bytes.length + chunk.length > 65536) throw const FormatException();
      bytes.addAll(chunk);
    }
    return bytes;
  }

  // przerywa bieżące wyszukiwanie adresu
  @override
  Future<void> cancel() async {
    _active?.stop(GeocodingFailureKind.cancelled);
    _client?.close();
  }

  // kończy działanie usługi i przerywa trwające zapytanie
  @override
  void dispose() {
    _disposed = true;
    unawaited(cancel());
  }
}

// ten obiekt zapamiętuje pierwszy powód zatrzymania i kończy oczekujące czynności
class _AddressRequest {
  StreamIterator<List<int>>? body;
  final abort = Completer<void>();
  final _stopped = Completer<GeocodingFailure>();
  GeocodingFailure? _failure;
  // przerywa zapytanie z podanym powodem
  void stop(GeocodingFailureKind kind) {
    if (_failure != null) return;
    _failure = GeocodingFailure(kind);
    // ten sygnał zatrzymuje zapytanie sieciowe
    abort.complete();
    // ten sygnał przerywa czekanie na wynik
    _stopped.complete(_failure);
  }

  // sprawdza czy zapytanie nadal trwa
  void ensureActive() {
    if (_failure != null) throw _failure!;
  }

  // czeka na wynik albo zatrzymanie zapytania
  Future<T> wait<T>(Future<T> future) {
    ensureActive();
    return Future.any([
      future,
      _stopped.future.then<T>((error) => throw error),
    ]);
  }
}
