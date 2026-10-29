import 'package:flutter/material.dart';

import '../view_data/refueling_view_data.dart';
import '../widgets/page_heading.dart';
import '../widgets/refueling_history_card.dart';
import 'refueling_details_screen.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({
    required this.onAddRefueling,
    this.entries = const [],
    this.onOpenEntry,
    super.key,
  });

  final VoidCallback onAddRefueling;
  final List<RefuelingViewData> entries;
  final ValueChanged<RefuelingViewData>? onOpenEntry;

  Widget _content(Widget child, {double top = 0, double bottom = 0}) => Padding(
    padding: EdgeInsets.fromLTRB(20, top, 20, bottom),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: SizedBox(width: double.infinity, child: child),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Sortowanie dotyczy wyłącznie prezentacji, bez modyfikowania źródłowej listy.
    final sorted = List<RefuelingViewData>.of(entries)
      ..sort((a, b) {
        final time = (b.sortTime ?? b.dateTime).compareTo(
          a.sortTime ?? a.dateTime,
        );
        return time != 0 ? time : (b.id ?? 0).compareTo(a.id ?? 0);
      });
    final groups = <DateTime, List<RefuelingViewData>>{};
    for (final entry in sorted) {
      final month = DateTime(entry.dateTime.year, entry.dateTime.month);
      groups.putIfAbsent(month, () => []).add(entry);
    }

    return CustomScrollView(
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
        if (entries.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: _content(
              _EmptyHistory(onAddRefueling: onAddRefueling),
              bottom: 28,
            ),
          )
        else ...[
          for (final group in groups.entries) ...[
            SliverToBoxAdapter(
              child: _content(
                Text(
                  MaterialLocalizations.of(context).formatMonthYear(group.key),
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                top: 8,
                bottom: 12,
              ),
            ),
            SliverList.builder(
              itemCount: group.value.length,
              itemBuilder: (context, index) {
                final entry = group.value[index];
                return _content(
                  RefuelingHistoryCard(
                    entry: entry,
                    onTap: onOpenEntry != null
                        ? () => onOpenEntry!(entry)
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
          ],
          const SliverToBoxAdapter(child: SizedBox(height: 16)),
        ],
      ],
    );
  }
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory({required this.onAddRefueling});

  final VoidCallback onAddRefueling;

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
