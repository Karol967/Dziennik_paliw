// tutaj trzymamy pozycję i adres wybrane w formularzu tankowania

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../services/location_service.dart';
import '../../services/geocoding_service.dart';
import '../../data/geocoding_settings_store.dart';

// łączy usługi telefonu i adresów z formularzem
class LocationController extends ChangeNotifier {
  // przygotowuje usługę adresów i przywraca zapisaną pozycję przy edycji
  LocationController(
    this._service, {
    double? latitude,
    double? longitude,
    this.address,
    GeocodingService? geocodingService,
    GeocodingCache? geocodingCache,
  }) : _geocoding =
           geocodingService ??
           // domyślnie ustawienia adresów czytamy z pliku na telefonie
           HttpGeocodingService(
             store: FileGeocodingSettingsStore.shared,
             cache: geocodingCache,
           ),
       // przy edycji odtwarzamy pozycję jeśli zapisano obie współrzędne
       fix = latitude == null || longitude == null
           ? null
           : LocationFix(latitude: latitude, longitude: longitude) {
    if ((latitude == null) != (longitude == null)) {
      throw ArgumentError('Współrzędne muszą tworzyć parę.');
    }
  }
  final LocationService _service;
  final GeocodingService _geocoding;
  GeocodingService get geocodingService => _geocoding;
  // tu jest pozycja przyjęta w formularzu
  LocationFix? fix;
  // niedokładny wynik czeka osobno na akceptację
  LocationFix? pendingFix;
  String? address;
  String? message;
  LocationFailureKind? failure;
  bool loading = false;
  bool _disposed = false;
  // numer pomiaru odróżnia bieżący wynik od spóźnionego
  int _generation = 0;
  Future<void>? _pending;
  Future<void>? get pendingOperation => _pending;
  bool addressLoading = false;
  String? addressMessage;
  GeocodingFailureKind? addressFailure;
  // pobieranie adresu ma własny licznik prób
  int _addressGeneration = 0;
  Future<void>? _pendingAddress;
  Future<void>? get pendingAddressOperation => _pendingAddress;

  // uruchamia pobieranie adresu dla aktualnej pozycji
  Future<void> fetchAddress() {
    // adres można pobrać dopiero gdy mamy pozycję i żadne pobieranie nie trwa
    if (_disposed || loading || addressLoading || fix == null) {
      return _pendingAddress ?? Future.value();
    }
    return _pendingAddress = _fetchAddress();
  }

  // pobiera adres i pomija odpowiedź jeśli w międzyczasie zmieniła się pozycja lub przerwano pobieranie
  Future<void> _fetchAddress() async {
    final generation = ++_addressGeneration;
    // zapamiętujemy współrzędne z chwili rozpoczęcia zapytania
    final position = fix!;
    addressLoading = true;
    addressMessage = null;
    addressFailure = null;
    // po zmianie stanu formularz pokaże ładowanie adresu
    _notify();
    try {
      // usługa przelicza współrzędne na przybliżony adres
      final result = await _geocoding.reverse(
        position.latitude,
        position.longitude,
      );
      // odrzucamy spóźnioną odpowiedź dla anulowanego zapytania
      if (_disposed || generation != _addressGeneration) return;
      address = result.address;
      // komunikat podpowiada skąd wziął się wynik
      addressMessage = result.fromCache
          ? 'Adres odczytano z pamięci podręcznej. Możesz go poprawić.'
          : 'Pobrano przybliżony adres. Sprawdź go i w razie potrzeby popraw.';
    } on GeocodingFailure catch (error) {
      if (!_disposed && generation == _addressGeneration) {
        // zapamiętujemy rodzaj błędu i tekst do pokazania na ekranie
        addressFailure = error.kind;
        addressMessage = error.message;
      }
    } catch (_) {
      if (!_disposed && generation == _addressGeneration) {
        addressFailure = GeocodingFailureKind.server;
        addressMessage = const GeocodingFailure(GeocodingFailureKind.server)
            .message;
      }
    } finally {
      if (!_disposed && generation == _addressGeneration) {
        // po zakończeniu aktualnej próby zdejmujemy stan ładowania
        addressLoading = false;
        _notify();
      }
    }
  }

  // przerywa pobieranie adresu i opcjonalnie wyświetla komunikat
  Future<void> cancelAddress({bool showMessage = true}) async {
    // po anulowaniu poprzednia odpowiedź nie może już zmienić adresu
    ++_addressGeneration;
    final wasLoading = addressLoading;
    addressLoading = false;
    if (wasLoading && showMessage) {
      addressMessage = const GeocodingFailure(GeocodingFailureKind.cancelled)
          .message;
      addressFailure = null;
    }
    // od razu odświeżamy ekran jeśli adres był właśnie pobierany
    if (wasLoading) _notify();
    try {
      await _geocoding.cancel();
    } catch (_) {
      // w razie błędu anulowania formularz nadal działa
    }
  }

  // zapisuje ręcznie wpisany adres i przerywa trwające wyszukiwanie
  void setAddress(String value) {
    if (value == (address ?? '')) return;
    // przerywamy zapytanie żeby odpowiedź z sieci nie nadpisała ręcznego wpisu
    unawaited(cancelAddress(showMessage: false));
    // pusty tekst oznacza brak adresu w zapisywanym tankowaniu
    address = value.isEmpty ? null : value;
    addressMessage = null;
    addressFailure = null;
    _notify();
  }

  // czyści sam adres i zostawia współrzędne
  void removeAddress() {
    setAddress('');
    addressMessage =
        'Usunięto adres z formularza. Współrzędne pozostają zachowane.';
    _notify();
  }

  // uruchamia pomiar pozycji jeśli żaden już nie trwa
  Future<void> fetch() {
    if (loading || _disposed) return _pending ?? Future.value();
    return _pending = _fetch();
  }

  // pobiera pozycję i pyta o zgodę przy mało dokładnym wyniku
  Future<void> _fetch() async {
    // przy nowym pomiarze przerywamy wyszukiwanie adresu dla starej pozycji
    unawaited(cancelAddress(showMessage: false));
    final generation = ++_generation;
    loading = true;
    message = null;
    failure = null;
    // czyścimy wcześniejszy wynik czekający na decyzję
    pendingFix = null;
    _notify();
    try {
      // telefon zwraca pozycję albo błąd
      final result = await _service.fetch();
      // wynik ma znaczenie tylko dla nadal otwartego formularza i bieżącego pomiaru
      if (_disposed || generation != _generation) return;
      if (result.requiresConfirmation) {
        // mniej dokładną pozycję pokazujemy do akceptacji przed użyciem
        pendingFix = result;
        message = 'Pomiar jest przybliżony lub ma małą dokładność. Może wskazywać okolicę zamiast konkretnej stacji. Czy użyć tego pomiaru?';
      } else {
        // wystarczająco dokładny pomiar przyjmujemy od razu
        _apply(result);
      }
    } on LocationFailure catch (error) {
      if (!_disposed && generation == _generation) {
        failure = error.kind;
        message = error.message;
      }
    } catch (_) {
      if (!_disposed && generation == _generation) {
        failure = LocationFailureKind.unavailable;
        message = const LocationFailure(LocationFailureKind.unavailable)
            .message;
      }
    } finally {
      if (!_disposed && generation == _generation) {
        loading = false;
        _notify();
      }
    }
  }

  // przyjmuje nową pozycję i czyści adres poprzedniej
  void _apply(LocationFix value) {
    unawaited(cancelAddress(showMessage: false));
    fix = value;
    // po zmianie pozycji stary adres przestaje do niej pasować
    address = null;
    addressMessage = null;
    addressFailure = null;
    pendingFix = null;
    failure = null;
    message = 'Pobrano lokalizację.';
  }

  // używa przybliżonego pomiaru po potwierdzeniu
  void acceptPending() {
    if (pendingFix == null || loading) return;
    // zatwierdzony pomiar staje się pozycją formularza
    _apply(pendingFix!);
    _notify();
  }

  // odrzuca nowy pomiar i zachowuje poprzednią lokalizację
  void discardPending() {
    pendingFix = null;
    message = fix == null && address == null
        ? 'Pominięto nowy pomiar. Lokalizacja nie została dodana.'
        : 'Pominięto nowy pomiar. Dotychczasowa lokalizacja pozostaje zachowana.';
    _notify();
  }

  // usuwa pozycję i adres z formularza
  void remove() {
    if (loading) return;
    unawaited(cancelAddress(showMessage: false));
    // po usunięciu formularz nie ma już pozycji ani adresu
    fix = null;
    address = null;
    addressMessage = null;
    addressFailure = null;
    pendingFix = null;
    message = 'Usunięto lokalizację z formularza.';
    failure = null;
    _notify();
  }

  // przerywa pobieranie adresu i pomiar pozycji
  Future<void> cancel({bool showMessage = true}) async {
    // najpierw przerywamy wyszukiwanie adresu
    await cancelAddress(showMessage: showMessage);
    if (!loading) return;
    // zmiana numeru pozwala zignorować wynik przerwanego pomiaru
    ++_generation;
    loading = false;
    if (showMessage) {
      message = const LocationFailure(LocationFailureKind.cancelled).message;
      failure = null;
    }
    _notify();
    try {
      await _service.cancel();
    } catch (_) {
      // w razie błędu zamykania pomiaru formularz nadal działa
    }
  }

  // otwiera ustawienia lokalizacji lub uprawnień aplikacji
  Future<void> openSettings({required bool location}) async {
    try {
      // wybieramy ustawienia lokalizacji telefonu albo ustawienia samej aplikacji
      final opened = location
          ? await _service.openLocationSettings()
          : await _service.openAppSettings();
      if (!opened) {
        message =
            'Nie udało się otworzyć ustawień. Otwórz je ręcznie w telefonie.';
        _notify();
      }
    } catch (_) {
      message =
          'Nie udało się otworzyć ustawień. Otwórz je ręcznie w telefonie.';
      _notify();
    }
  }

  // odświeża formularz jeśli jest jeszcze otwarty
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  // kończy pomiar i zamyka usługę pobierania adresów
  @override
  void dispose() {
    // od tej chwili kontroler nie odświeża już formularza
    _disposed = true;
    ++_generation;
    unawaited(_service.cancel().catchError((Object _) {}));
    _geocoding.dispose();
    super.dispose();
  }
}
