import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../services/location_service.dart';
import '../../services/geocoding_service.dart';
import '../../data/geocoding_settings_store.dart';

class LocationController extends ChangeNotifier {
  LocationController(
    this._service, {
    double? latitude,
    double? longitude,
    this.address,
    GeocodingService? geocodingService,
    GeocodingCache? geocodingCache,
  }) : _geocoding =
           geocodingService ??
           HttpGeocodingService(
             store: FileGeocodingSettingsStore.shared,
             cache: geocodingCache,
           ),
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
  LocationFix? fix;
  LocationFix? pendingFix;
  String? address;
  String? message;
  LocationFailureKind? failure;
  bool loading = false;
  bool _disposed = false;
  int _generation = 0;
  Future<void>? _pending;
  Future<void>? get pendingOperation => _pending;
  bool addressLoading = false;
  String? addressMessage;
  GeocodingFailureKind? addressFailure;
  int _addressGeneration = 0;
  Future<void>? _pendingAddress;
  Future<void>? get pendingAddressOperation => _pendingAddress;

  Future<void> fetchAddress() {
    if (_disposed || loading || addressLoading || fix == null) {
      return _pendingAddress ?? Future.value();
    }
    return _pendingAddress = _fetchAddress();
  }

  Future<void> _fetchAddress() async {
    final generation = ++_addressGeneration;
    final position = fix!;
    addressLoading = true;
    addressMessage = null;
    addressFailure = null;
    _notify();
    try {
      final result = await _geocoding.reverse(
        position.latitude,
        position.longitude,
      );
      if (_disposed || generation != _addressGeneration) return;
      address = result.address;
      addressMessage = result.fromCache
          ? 'Adres odczytano z pamięci podręcznej. Możesz go poprawić.'
          : 'Pobrano przybliżony adres. Sprawdź go i w razie potrzeby popraw.';
    } on GeocodingFailure catch (error) {
      if (!_disposed && generation == _addressGeneration) {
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
        addressLoading = false;
        _notify();
      }
    }
  }

  Future<void> cancelAddress({bool showMessage = true}) async {
    ++_addressGeneration;
    final wasLoading = addressLoading;
    addressLoading = false;
    if (wasLoading && showMessage) {
      addressMessage = const GeocodingFailure(GeocodingFailureKind.cancelled)
          .message;
      addressFailure = null;
    }
    if (wasLoading) _notify();
    try {
      await _geocoding.cancel();
    } catch (_) {
      /* Anulowanie nie blokuje formularza. */
    }
  }

  void setAddress(String value) {
    if (value == (address ?? '')) return;
    unawaited(cancelAddress(showMessage: false));
    address = value.isEmpty ? null : value;
    addressMessage = null;
    addressFailure = null;
    _notify();
  }

  void removeAddress() {
    setAddress('');
    addressMessage =
        'Usunięto adres z formularza. Współrzędne pozostają zachowane.';
    _notify();
  }

  Future<void> fetch() {
    if (loading || _disposed) return _pending ?? Future.value();
    return _pending = _fetch();
  }

  Future<void> _fetch() async {
    unawaited(cancelAddress(showMessage: false));
    final generation = ++_generation;
    loading = true;
    message = null;
    failure = null;
    pendingFix = null;
    _notify();
    try {
      final result = await _service.fetch();
      if (_disposed || generation != _generation) return;
      if (result.requiresConfirmation) {
        pendingFix = result;
        message = 'Pomiar jest przybliżony lub ma małą dokładność. Może wskazywać okolicę zamiast konkretnej stacji. Czy użyć tego pomiaru?';
      } else {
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

  void _apply(LocationFix value) {
    unawaited(cancelAddress(showMessage: false));
    fix = value;
    address = null;
    addressMessage = null;
    addressFailure = null;
    pendingFix = null;
    failure = null;
    message = 'Pobrano lokalizację.';
  }

  void acceptPending() {
    if (pendingFix == null || loading) return;
    _apply(pendingFix!);
    _notify();
  }

  void discardPending() {
    pendingFix = null;
    message = fix == null && address == null
        ? 'Pominięto nowy pomiar. Lokalizacja nie została dodana.'
        : 'Pominięto nowy pomiar. Dotychczasowa lokalizacja pozostaje zachowana.';
    _notify();
  }

  void remove() {
    if (loading) return;
    unawaited(cancelAddress(showMessage: false));
    fix = null;
    address = null;
    addressMessage = null;
    addressFailure = null;
    pendingFix = null;
    message = 'Usunięto lokalizację z formularza.';
    failure = null;
    _notify();
  }

  Future<void> cancel({bool showMessage = true}) async {
    await cancelAddress(showMessage: showMessage);
    if (!loading) return;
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
      /* Zamykanie nie blokuje formularza. */
    }
  }

  Future<void> openSettings({required bool location}) async {
    try {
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

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    ++_generation;
    unawaited(_service.cancel().catchError((Object _) {}));
    _geocoding.dispose();
    super.dispose();
  }
}
