import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../services/location_service.dart';

class LocationController extends ChangeNotifier {
  LocationController(
    this._service, {
    double? latitude,
    double? longitude,
    this.address,
  }) : fix = latitude == null || longitude == null
           ? null
           : LocationFix(latitude: latitude, longitude: longitude) {
    if ((latitude == null) != (longitude == null)) {
      throw ArgumentError('Współrzędne muszą tworzyć parę.');
    }
  }
  final LocationService _service;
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

  Future<void> fetch() {
    if (loading || _disposed) return _pending ?? Future.value();
    return _pending = _fetch();
  }

  Future<void> _fetch() async {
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
    fix = value;
    address = null;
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
    fix = null;
    address = null;
    pendingFix = null;
    message = 'Usunięto lokalizację z formularza.';
    failure = null;
    _notify();
  }

  Future<void> cancel({bool showMessage = true}) async {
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
    super.dispose();
  }
}
