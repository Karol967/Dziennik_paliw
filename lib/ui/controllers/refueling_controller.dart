import 'package:flutter/foundation.dart';

import '../../data/refueling_repository.dart';
import '../../models/refueling.dart';

class RefuelingController extends ChangeNotifier {
  RefuelingController(this._repository);

  final RefuelingRepository _repository;
  List<Refueling> _entries = const [];
  Future<void>? _loading;
  bool _disposed = false;
  bool _saving = false;
  bool initialized = false;
  bool loaded = false;
  String? error;

  List<Refueling> get entries => _entries;
  bool get loading => _loading != null;

  Future<void> load() {
    if (_loading != null) return _loading!;
    final operation = _load();
    _loading = operation;
    return operation;
  }

  Future<void> _load() async {
    error = null;
    _notify();
    try {
      final entries = await _repository.getAll();
      _entries = List.unmodifiable(entries);
      loaded = true;
    } catch (_) {
      error = 'Nie udało się odczytać tankowań. Spróbuj ponownie.';
    } finally {
      initialized = true;
      _loading = null;
      _notify();
    }
  }

  Future<void> add(Refueling entry) async {
    if (_saving) throw StateError('Zapisywanie jest już w toku.');
    _saving = true;
    try {
      if (!loaded) await load();
      if (!loaded) throw StateError('Nie można otworzyć dziennika.');
      final saved = await _repository.create(entry);
      final updated = [..._entries, saved]
        ..sort((a, b) {
          final time = b.refueledAtUtc.compareTo(a.refueledAtUtc);
          return time != 0 ? time : b.id!.compareTo(a.id!);
        });
      _entries = List.unmodifiable(updated);
      _notify();
    } finally {
      _saving = false;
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
