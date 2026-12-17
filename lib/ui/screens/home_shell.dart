// tutaj mamy dolną nawigację i łączymy ekrany dziennika z danymi

import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/app_database.dart';
import '../../data/refueling_repository.dart';
import '../../models/fuel_type.dart';
import '../../services/geocoding_service.dart';
import '../controllers/refueling_controller.dart';
import '../view_data/refueling_view_mapper.dart';
import '../view_data/refueling_view_data.dart';

import 'dashboard_screen.dart';
import 'history_screen.dart';
import 'refueling_form_screen.dart';
import 'refueling_details_screen.dart';
import 'statistics_screen.dart';

// to główny widok dziennika z trzema zakładkami
class HomeShell extends StatefulWidget {
  const HomeShell({this.controller, this.accountPage, super.key});

  // po zalogowaniu dostajemy kontroler przypisany do konta
  final RefuelingController? controller;
  // jeśli jest przekazany ekran konta pokażemy do niego przycisk
  final WidgetBuilder? accountPage;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  // na początku wybrana jest pierwsza zakładka czyli pulpit
  int _selectedIndex = 0;
  // tu pamiętamy bazę tylko jeśli ten widok sam ją otworzył
  AppDatabase? _ownedDatabase;
  late final RefuelingController _controller;
  // formularze mogą korzystać z tych samych wcześniej pobranych adresów
  final _geocodingCache = GeocodingCache();

  // przygotowuje kontroler dziennika i zaczyna wczytywać tankowania
  @override
  void initState() {
    super.initState();
    // własna baza jest potrzebna tylko gdy nie przekazano kontrolera
    if (widget.controller == null) _ownedDatabase = AppDatabase();
    // korzystamy z przekazanego kontrolera albo tworzymy go dla własnej bazy
    _controller =
        widget.controller ??
        RefuelingController(RefuelingRepository(_ownedDatabase!));
    // odczyt zaczynamy w tle a ekran może już pokazać ładowanie
    if (!_controller.initialized) unawaited(_controller.load());
  }

  // zamyka bazę i kontroler jeśli ten ekran sam je utworzył
  @override
  void dispose() {
    // tu zamykamy tylko bazę stworzoną przez ten widok
    if (_ownedDatabase != null) {
      _controller.dispose();
      unawaited(_ownedDatabase!.close());
    }
    super.dispose();
  }

  // otwiera pusty formularz i podłącza zapis nowego wpisu
  void _openRefueling() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => RefuelingFormScreen(
          // przycisk zapisu w pustym formularzu wywoła dodawanie wpisu
          onSave: _controller.add,
          // przekazujemy wspólną pamięć wyników adresowych
          geocodingCache: _geocodingCache,
        ),
      ),
    );
  }

  // otwiera szczegóły wybranego tankowania
  void _openEntry(RefuelingViewData entry) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => RefuelingDetailsScreen(
          // szczegóły dostają wybrane tankowanie
          entry: entry,
          // ten sam kontroler pozwala zmienić albo usunąć wpis ze szczegółów
          controller: _controller,
          geocodingCache: _geocodingCache,
        ),
      ),
    );
  }

  // pokazuje zakładki i odświeża je kiedy zmienia się dziennik
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return ListenableBuilder(
      // zmiana w kontrolerze odświeża zawartość zakładek
      listenable: _controller,
      builder: (context, child) {
        final entries = _controller.entries;
        // pulpit potrzebuje pierwszego wpisu z listy ułożonej od najnowszego
        final latest = entries.isEmpty
            ? null
            : RefuelingViewMapper.fromModel(entries.first);
        return PopScope(
          // na pulpicie przycisk wstecz działa normalnie
          canPop: _selectedIndex == 0,
          onPopInvokedWithResult: (didPop, result) {
            // z historii albo statystyk przycisk wstecz najpierw wraca na pulpit
            if (!didPop && _selectedIndex != 0) {
              setState(() => _selectedIndex = 0);
            }
          },
          child: Scaffold(
            appBar: AppBar(
              toolbarHeight: 72,
              actions: [
                // przycisk konta pojawia się jeśli mamy widok do otwarcia
                if (widget.accountPage case final accountPage?)
                  IconButton(
                    tooltip: 'Moje konto',
                    icon: const Icon(Icons.account_circle_outlined),
                    onPressed: () => Navigator.of(context)
                        .push(MaterialPageRoute<void>(builder: accountPage)),
                  ),
              ],
              title: Row(
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Icon(
                        Icons.local_gas_station_rounded,
                        color: colors.onPrimaryContainer,
                        size: 24,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'FuelTrack',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
            // trzymamy zakładki w pamięci żeby zachować ich stan po przełączeniu
            body: SafeArea(
              bottom: false,
              // gdy trwa odczyt pokazujemy kółko zamiast zakładek
              child: !_controller.initialized || _controller.loading
                  ? const Center(
                      child: CircularProgressIndicator(
                        semanticsLabel: 'Wczytywanie tankowań',
                      ),
                    )
                  // po błędzie odczytu zamiast dziennika pokazujemy komunikat
                  : _controller.error != null
                  ? Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _controller.error!,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 16),
                            FilledButton(
                              // ten przycisk ponawia wczytanie bazy
                              onPressed: _controller.load,
                              child: const Text('Spróbuj ponownie'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : IndexedStack(
                      // na wierzchu pokazujemy tylko wybraną zakładkę
                      index: _selectedIndex,
                      children: [
                        // pulpit dostaje ostatni wpis i wyniki obliczeń
                        DashboardScreen(
                          onAddRefueling: _openRefueling,
                          onShowHistory: () =>
                              setState(() => _selectedIndex = 1),
                          latestEntry: latest,
                          onOpenEntry: _openEntry,
                          statistics: _controller.statistics,
                        ),
                        // historia dostaje listę wpisów oraz funkcję otwierania szczegółów
                        HistoryScreen(
                          onAddRefueling: _openRefueling,
                          records: entries,
                          onOpenEntry: _openEntry,
                        ),
                        // statystyki korzystają z wyników obliczonych przez kontroler
                        StatisticsScreen(
                          statistics: _controller.statistics,
                          // zaczynamy od jedynego paliwa z pomiarów albo od paliwa z ostatniego wpisu
                          // w pustym dzienniku wybieramy benzynę
                          defaultFuel:
                              _controller.statistics.measuredFuelTypes.length ==
                                  1
                              ? _controller.statistics.measuredFuelTypes.single
                              : _controller.entries.isEmpty
                              ? FuelType.petrol
                              : _controller.entries.first.fuelType,
                        ),
                      ],
                    ),
            ),
            bottomNavigationBar: NavigationBar(
              selectedIndex: _selectedIndex,
              // naciśnięcie przycisku na dole zmienia widoczną zakładkę
              onDestinationSelected: (index) =>
                  setState(() => _selectedIndex = index),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.dashboard_outlined),
                  selectedIcon: Icon(Icons.dashboard_rounded),
                  label: 'Pulpit',
                ),
                NavigationDestination(
                  icon: Icon(Icons.receipt_long_outlined),
                  selectedIcon: Icon(Icons.receipt_long_rounded),
                  label: 'Historia',
                ),
                NavigationDestination(
                  icon: Icon(Icons.bar_chart_outlined),
                  selectedIcon: Icon(Icons.bar_chart_rounded),
                  label: 'Statystyki',
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
