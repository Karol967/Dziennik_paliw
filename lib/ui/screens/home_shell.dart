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

class HomeShell extends StatefulWidget {
  const HomeShell({this.controller, this.accountPage, super.key});

  final RefuelingController? controller;
  final WidgetBuilder? accountPage;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _selectedIndex = 0;
  AppDatabase? _ownedDatabase;
  late final RefuelingController _controller;
  final _geocodingCache = GeocodingCache();

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) _ownedDatabase = AppDatabase();
    _controller =
        widget.controller ??
        RefuelingController(RefuelingRepository(_ownedDatabase!));
    if (!_controller.initialized) unawaited(_controller.load());
  }

  @override
  void dispose() {
    if (_ownedDatabase != null) {
      _controller.dispose();
      unawaited(_ownedDatabase!.close());
    }
    super.dispose();
  }

  void _openRefueling() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => RefuelingFormScreen(
          onSave: _controller.add,
          geocodingCache: _geocodingCache,
        ),
      ),
    );
  }

  void _openEntry(RefuelingViewData entry) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => RefuelingDetailsScreen(
          entry: entry,
          controller: _controller,
          geocodingCache: _geocodingCache,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return ListenableBuilder(
      listenable: _controller,
      builder: (context, child) {
        final entries = _controller.entries;
        final latest = entries.isEmpty
            ? null
            : RefuelingViewMapper.fromModel(entries.first);
        return PopScope(
          canPop: _selectedIndex == 0,
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop && _selectedIndex != 0) {
              setState(() => _selectedIndex = 0);
            }
          },
          child: Scaffold(
            appBar: AppBar(
              toolbarHeight: 72,
              actions: [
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
            body: SafeArea(
              bottom: false,
              child: !_controller.initialized || _controller.loading
                  ? const Center(
                      child: CircularProgressIndicator(
                        semanticsLabel: 'Wczytywanie tankowań',
                      ),
                    )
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
                              onPressed: _controller.load,
                              child: const Text('Spróbuj ponownie'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : IndexedStack(
                      index: _selectedIndex,
                      children: [
                        DashboardScreen(
                          onAddRefueling: _openRefueling,
                          onShowHistory: () =>
                              setState(() => _selectedIndex = 1),
                          latestEntry: latest,
                          onOpenEntry: _openEntry,
                          statistics: _controller.statistics,
                        ),
                        HistoryScreen(
                          onAddRefueling: _openRefueling,
                          records: entries,
                          onOpenEntry: _openEntry,
                        ),
                        StatisticsScreen(
                          statistics: _controller.statistics,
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
