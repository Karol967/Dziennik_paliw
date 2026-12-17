// tutaj obsługujemy zmiany w dzienniku i odświeżamy ekrany po zapisie

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/refueling_repository.dart';
import '../../logic/refueling_validation.dart';
import '../../logic/fuel_statistics.dart';
import '../../models/refueling.dart';

// kontroler stoi między ekranami a bazą i informuje o zmianach
class RefuelingController extends ChangeNotifier {
  RefuelingController(this._repository);

  final RefuelingRepository _repository;
  // to aktualna lista wpisów z którą pracują ekrany
  List<Refueling> _entries = const [];
  // na początku statystyki liczymy dla pustej listy
  FuelStatistics _statistics = FuelStatistics([]);
  FuelStatistics get statistics => _statistics;
  // zapamiętujemy trwający odczyt żeby dało się na niego poczekać
  Future<void>? _loading;
  bool _disposed = false;
  // ten znacznik pozwala pilnować jednego zapisu na raz
  Completer<void>? _saving;
  // licznik zmienia się przy każdej podmianie listy po zapisie
  int _revision = 0;
  // to mówi czy pierwsza próba odczytu już się zakończyła
  bool initialized = false;
  // to mówi czy udało się pobrać wpisy z bazy
  bool loaded = false;
  String? error;

  List<Refueling> get entries => _entries;
  bool get loading => _loading != null;

  // czeka na odczyt i zapis przed zamknięciem dziennika
  Future<void> waitForPendingOperations() async {
    // jeśli odczyt albo zapis trwa czekamy na jego koniec
    await Future.wait([?_loading, ?_saving?.future]);
  }

  // szuka tankowania na aktualnej liście po id
  Refueling? findById(int id) {
    for (final entry in _entries) {
      if (entry.id == id) return entry;
    }
    // gdy id nie pasuje do żadnego wpisu zwracamy null
    return null;
  }

  // uruchamia odczyt albo zwraca ten który już trwa
  Future<void> load() {
    // zamknięty dziennik już nie rozpoczyna odczytu
    if (_disposed) return Future.value();
    // kolejne wywołanie korzysta z odczytu który już trwa
    if (_loading != null) return _loading!;
    // zapisujemy że odczyt już trwa zanim powiadomimy ekrany
    final operation = Future<void>.microtask(_load);
    _loading = operation;
    return operation;
  }

  // wczytuje wpisy z bazy i oblicza dla nich statystyki
  Future<void> _load() async {
    if (_disposed) {
      _loading = null;
      return;
    }
    // zapamiętujemy wersję listy z początku odczytu
    final revision = _revision;
    // przed następną próbą czyścimy poprzedni komunikat
    error = null;
    // ekran dostaje sygnał że trwa ładowanie
    _notify();
    try {
      // pobieramy gotowe obiekty tankowań z repozytorium
      final entries = await _repository.getAll();
      // pomijamy spóźniony wynik jeśli dziennik zamknięto albo lista jest już nowsza
      if (_disposed || revision != _revision) return;
      // ekrany mogą czytać listę bez zmieniania jej w miejscu
      _entries = List.unmodifiable(entries);
      // po odczycie liczymy statystyki dla wczytanych wpisów
      _statistics = FuelStatistics(_entries);
      // od tej chwili można zapisywać tankowania
      loaded = true;
    } catch (_) {
      // błąd pokazujemy tylko jeśli odczyt jest nadal aktualny
      if (!_disposed && revision == _revision) {
        error = 'Nie udało się odczytać tankowań. Spróbuj ponownie.';
      }
    } finally {
      // pierwszą próbę odczytu uznajemy za zakończoną również po błędzie
      if (!_disposed) initialized = true;
      // odczyt dobiegł końca więc można rozpocząć nowy
      _loading = null;
      _notify();
    }
  }

  // sprawdza przebieg i dodaje nowe tankowanie
  Future<void> add(Refueling entry) async {
    await _mutate(() async {
      // porównujemy przebieg z wcześniejszymi i późniejszymi tankowaniami
      RefuelingValidation.chronology(entry, _entries);
      // baza oddaje zapisany wpis z nadanym id
      final saved = await _repository.create(entry);
      // dokładamy zapisany wpis i odświeżamy dane
      _replace([..._entries, saved]);
    });
  }

  // sprawdza przebieg i zapisuje zmiany w istniejącym tankowaniu
  Future<void> update(Refueling entry) async {
    await _mutate(() async {
      // przy edycji musimy wiedzieć który wpis zmienić
      if (entry.id == null) throw ArgumentError('Wymagane ID wpisu.');
      // po edycji przebieg nadal musi pasować do dat pozostałych wpisów
      RefuelingValidation.chronology(entry, _entries);
      // jeśli wpis zniknął z bazy usuwamy go też z listy i zgłaszamy błąd
      if (!await _repository.update(entry)) {
        _replace(_entries.where((item) => item.id != entry.id));
        throw const MissingRefuelingException();
      }
      // podmieniamy starą wersję wpisu na zapisaną
      _replace([..._entries.where((item) => item.id != entry.id), entry]);
    });
  }

  // usuwa tankowanie z bazy i z aktualnej listy
  Future<void> delete(int id) async {
    await _mutate(() async {
      // repozytorium potwierdza czy wiersz został usunięty
      final deleted = await _repository.delete(id);
      // odświeżona lista już nie zawiera usuniętego wpisu
      _replace(_entries.where((entry) => entry.id != id));
      // gdy wpis już wcześniej zniknął ekran dostaje komunikat
      if (!deleted) throw const MissingRefuelingException();
    });
  }

  // sortuje nową listę i przelicza statystyki po zmianach
  void _replace(Iterable<Refueling> entries) {
    if (_disposed) return;
    // trwający odczyt nie może nadpisać świeższej listy
    _revision++;
    error = null;
    final sorted = entries.toList()
      ..sort((a, b) {
        // najpierw porównujemy daty od najnowszej
        final time = b.refueledAtUtc.compareTo(a.refueledAtUtc);
        // przy tym samym czasie wyższe id trafia na początek
        return time != 0 ? time : b.id!.compareTo(a.id!);
      });
    _entries = List.unmodifiable(sorted);
    // po zmianie listy liczymy wyniki dla pulpitu i statystyk
    _statistics = FuelStatistics(_entries);
    _notify();
  }

  // pilnuje żeby baza była gotowa i żeby zmiany zapisywały się pojedynczo
  Future<void> _mutate(Future<void> Function() operation) async {
    if (_disposed) throw StateError('Dziennik został zamknięty.');
    // odrzucamy kolejny zapis dopóki poprzedni trwa
    if (_saving != null) throw StateError('Operacja jest już w toku.');
    // zapisujemy znacznik który można śledzić przy zamykaniu dziennika
    final saving = _saving = Completer<void>();
    try {
      // przed zapisem potrzebujemy listy do sprawdzenia przebiegu
      if (!loaded) await load();
      // w trakcie czekania na odczyt konto mogło już zostać zamknięte
      if (_disposed) throw StateError('Dziennik został zamknięty.');
      // po nieudanym odczycie przerywamy zapis
      if (!loaded) throw StateError('Nie można otworzyć dziennika.');
      // dopiero teraz wykonujemy dodanie edycję albo usunięcie
      await operation();
    } finally {
      // zwalniamy blokadę zapisu także po błędzie
      _saving = null;
      // dajemy znać kodowi który czeka na koniec zapisu
      saving.complete();
    }
  }

  // odświeża ekrany dopóki dziennik jest otwarty
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  // oznacza dziennik jako zamknięty i kończy powiadamianie ekranów
  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
