// tutaj jest wygląd pojedynczego tankowania na liście historii

import 'package:flutter/material.dart';

import '../view_data/refueling_view_data.dart';

class RefuelingHistoryCard extends StatelessWidget {
  const RefuelingHistoryCard({
    required this.entry,
    required this.onTap,
    super.key,
  });

  final RefuelingViewData entry;
  final VoidCallback onTap;

  // pokazuje skrót danych i otwiera szczegóły po naciśnięciu karty
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final localizations = MaterialLocalizations.of(context);
    final date = localizations.formatCompactDate(entry.dateTime);
    final time = localizations.formatTimeOfDay(
      TimeOfDay.fromDateTime(entry.dateTime),
      alwaysUse24HourFormat: true,
    );

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '$date • $time',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  final station = Text(
                    entry.stationOrFuel,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  );
                  final amount = DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Text(
                        '${entry.cost} zł',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: colors.onPrimaryContainer,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  );
                  if (constraints.maxWidth < 300 ||
                      MediaQuery.textScalerOf(context).scale(14) > 18) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [station, const SizedBox(height: 12), amount],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: station),
                      const SizedBox(width: 12),
                      Flexible(child: amount),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              Text(
                '${entry.fuel} • ${entry.liters} l',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 4),
              Text(
                '${entry.odometer} km',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              if (entry.fullTank) ...[
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Chip(
                    avatar: Icon(
                      Icons.check_circle_outline_rounded,
                      size: 18,
                      color: colors.onSecondaryContainer,
                    ),
                    label: const Text('Do pełna'),
                    labelStyle: theme.textTheme.labelMedium?.copyWith(
                      color: colors.onSecondaryContainer,
                    ),
                    backgroundColor: colors.secondaryContainer,
                    side: BorderSide.none,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
