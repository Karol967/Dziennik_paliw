import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/refueling_repository.dart';
import '../../logic/refueling_validation.dart';
import '../../logic/fuel_statistics.dart';
import '../../models/refueling.dart';

class RefuelingController extends ChangeNotifier {
  RefuelingController(this._repository);

  final RefuelingRepository _repository;
  List<Refueling> _entries = const [];
  FuelStatistics _statistics = FuelStatistics([]);
  FuelStatistics get statistics => _statistics;
  Future<void>? _loading;
  bool _disposed = false;
  Completer<void>? _saving;
  int _revision = 0;
  bool initialized = false;
  bool loaded = false;
  String? error;

  List<Refueling> get entries => _entries;
  bool get loading => _loading != null;

  Future<void> waitForPendingOperations() async {
    await Future.wait([?_loading, ?_saving?.future]);
  }

  Refueling? findById(int id) {
    for (final entry in _entries) {
      if (entry.id == id) return entry;
    }
    return null;
  }

  Future<void> load() {
    if (_disposed) return Future.value();
    if (_loading != null) return _loading!;
    // Ustawiamy _loading przed pierwszym notify, także dla reentrantnego listenera.
    final operation = Future<void>.microtask(_load);
    _loading = operation;
    return operation;
  }

  Future<void> _load() async {
    if (_disposed) {
      _loading = null;
      return;
    }
    final revision = _revision;
    error = null;
    _notify();
    try {
      final entries = await _repository.getAll();
      if (_disposed || revision != _revision) return;
      _entries = List.unmodifiable(entries);
      _statistics = FuelStatistics(_entries);
      loaded = true;
    } catch (_) {
      if (!_disposed && revision == _revision) {
        error = 'Nie udało się odczytać tankowań. Spróbuj ponownie.';
      }
    } finally {
      if (!_disposed) initialized = true;
      _loading = null;
      _notify();
    }
  }

  Future<void> add(Refueling entry) async {
    await _mutate(() async {
      RefuelingValidation.chronology(entry, _entries);
      final saved = await _repository.create(entry);
      _replace([..._entries, saved]);
    });
  }

  Future<void> update(Refueling entry) async {
    await _mutate(() async {
      if (entry.id == null) throw ArgumentError('Wymagane ID wpisu.');
      RefuelingValidation.chronology(entry, _entries);
      if (!await _repository.update(entry)) {
        _replace(_entries.where((item) => item.id != entry.id));
        throw const MissingRefuelingException();
      }
      _replace([..._entries.where((item) => item.id != entry.id), entry]);
    });
  }

  Future<void> delete(int id) async {
    await _mutate(() async {
      final deleted = await _repository.delete(id);
      _replace(_entries.where((entry) => entry.id != id));
      if (!deleted) throw const MissingRefuelingException();
    });
  }

  void _replace(Iterable<Refueling> entries) {
    if (_disposed) return;
    _revision++;
    error = null;
    final sorted = entries.toList()
      ..sort((a, b) {
        final time = b.refueledAtUtc.compareTo(a.refueledAtUtc);
        return time != 0 ? time : b.id!.compareTo(a.id!);
      });
    _entries = List.unmodifiable(sorted);
    _statistics = FuelStatistics(_entries);
    _notify();
  }

  Future<void> _mutate(Future<void> Function() operation) async {
    if (_disposed) throw StateError('Dziennik został zamknięty.');
    if (_saving != null) throw StateError('Operacja jest już w toku.');
    final saving = _saving = Completer<void>();
    try {
      if (!loaded) await load();
      if (_disposed) throw StateError('Dziennik został zamknięty.');
      if (!loaded) throw StateError('Nie można otworzyć dziennika.');
      await operation();
    } finally {
      _saving = null;
      saving.complete();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
