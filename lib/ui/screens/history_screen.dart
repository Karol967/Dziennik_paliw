// tutaj pokazujemy zapisane tankowania w grupach według miesiąca

import 'package:flutter/material.dart';

import '../../models/refueling.dart';
import '../view_data/refueling_view_data.dart';
import '../view_data/refueling_view_mapper.dart';
import '../widgets/page_heading.dart';
import '../widgets/refueling_history_card.dart';
import 'refueling_details_screen.dart';

// historia dostaje zapisane tankowania i przekazuje użytkownika do szczegółów
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
    required this.onAddRefueling,
    this.entries = const [],
    this.onOpenEntry,
    this.records,
    super.key,
  });

  final VoidCallback onAddRefueling;
  final List<RefuelingViewData> entries;
  final ValueChanged<RefuelingViewData>? onOpenEntry;
  // przygotowujemy tekst dopiero gdy potrzebna jest karta danego wpisu
  final List<Refueling>? records;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  // tu przechowujemy układ listy gotowy do wyświetlenia
  late List<Object> _rows; // DateTime: nagłówek miesiąca; int: indeks rekordu.

  // przygotowuje kolejność wpisów przy otwarciu historii
  @override
  void initState() {
    super.initState();
    _prepareRows();
  }

  // przygotowuje listę od nowa gdy zmienią się dane
  @override
  void didUpdateWidget(covariant HistoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // gdy dostajemy modele wystarczy przygotować wiersze po zmianie listy
    if (widget.records == null ||
        !identical(widget.records, oldWidget.records)) {
      _prepareRows();
    }
  }

  // sortuje wpisy od najnowszych i dodaje nagłówki miesięcy
  void _prepareRows() {
    final models = widget.records;
    final views = widget.entries;
    // sortujemy numery pozycji na liście zamiast przenosić całe wpisy
    final order = List.generate(
      models?.length ?? views.length,
      (index) => index,
    );
    // do ustalenia kolejności używamy zapisanego czasu utc
    DateTime time(int index) => models != null
        ? models[index].refueledAtUtc
        : views[index].sortTime ?? views[index].dateTime;
    int id(int index) =>
        models != null ? models[index].id ?? 0 : views[index].id ?? 0;
    order.sort((a, b) {
      final comparison = time(b).compareTo(time(a));
      // przy tej samej chwili wyżej trafia wpis z większym id
      return comparison != 0 ? comparison : id(b).compareTo(id(a));
    });
    final groups = <DateTime, List<int>>{};
    for (final index in order) {
      // do grupowania bierzemy lokalną datę z chwili tankowania
      final date = models != null
          ? models[index].refueledAtUtc.add(
              Duration(minutes: models[index].utcOffsetMinutes),
            )
          : views[index].dateTime;
      // pierwszy dzień miesiąca wystarcza jako wspólny klucz grupy
      groups.putIfAbsent(DateTime(date.year, date.month), () => []).add(index);
    }
    // każda grupa trafia na listę jako nagłówek i wpisy pod nim
    _rows = [
      for (final group in groups.entries) ...[group.key, ...group.value],
    ];
  }

  // przygotowuje tekst dla pojedynczej karty tankowania
  RefuelingViewData _view(int index) => widget.records == null
      ? widget.entries[index]
      : RefuelingViewMapper.fromModel(widget.records![index]);

  // dodaje odstępy i ogranicza szerokość treści na dużym ekranie
  Widget _content(Widget child, {double top = 0, double bottom = 0}) => Padding(
    padding: EdgeInsets.fromLTRB(20, top, 20, bottom),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: SizedBox(width: double.infinity, child: child),
      ),
    ),
  );

  // pokazuje listę kart albo informację o pustym dzienniku
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return CustomScrollView(
      // flutter może zapamiętać przewinięcie historii
      key: const PageStorageKey('history'),
      slivers: [
        SliverToBoxAdapter(
          child: _content(
            const PageHeading(
              title: 'Historia tankowań',
              subtitle: 'Wszystkie wizyty na stacji, od najnowszej.',
            ),
            top: 12,
            bottom: 24,
          ),
        ),
        // bez wpisów pokazujemy przejście do pustego formularza
        if (_rows.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: _content(
              _EmptyHistory(onAddRefueling: widget.onAddRefueling),
              bottom: 28,
            ),
          )
        else ...[
          // przewijana lista buduje tylko potrzebne w tym momencie wiersze
          SliverList.builder(
            itemCount: _rows.length,
            itemBuilder: (context, index) {
              final row = _rows[index];
              // data na liście zamienia się w nagłówek miesiąca
              if (row is DateTime) {
                return _content(
                  Text(
                    MaterialLocalizations.of(context).formatMonthYear(row),
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  top: 8,
                  bottom: 12,
                );
              }
              // dopiero tutaj zamieniamy wpis na tekst do pokazania na karcie
              final entry = _view(row as int);
              return _content(
                RefuelingHistoryCard(
                  entry: entry,
                  // używamy przekazanej nawigacji albo otwieramy sam podgląd szczegółów
                  onTap: widget.onOpenEntry != null
                      ? () => widget.onOpenEntry!(entry)
                      : () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (context) =>
                                RefuelingDetailsScreen(entry: entry),
                          ),
                        ),
                ),
                bottom: 12,
              );
            },
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 16)),
        ],
      ],
    );
  }
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory({required this.onAddRefueling});

  final VoidCallback onAddRefueling;

  // pokazuje przycisk dodania pierwszego tankowania
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 36,
              backgroundColor: colors.primaryContainer,
              child: Icon(
                Icons.receipt_long_outlined,
                size: 32,
                color: colors.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Jeszcze bez wpisów',
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Tutaj pojawią się Twoje tankowania, ich koszty i szczegóły. '
              'Zacznij od pierwszego wpisu.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onAddRefueling,
                child: const Text(
                  'Dodaj tankowanie',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
