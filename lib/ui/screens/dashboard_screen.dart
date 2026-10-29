import 'package:flutter/material.dart';

import '../widgets/summary_metric_card.dart';
import '../widgets/refueling_history_card.dart';
import '../view_data/refueling_view_data.dart';
import 'refueling_details_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    required this.onAddRefueling,
    required this.onShowHistory,
    this.latestEntry,
    this.onOpenEntry,
    super.key,
  });

  final VoidCallback onAddRefueling;
  final VoidCallback onShowHistory;
  final RefuelingViewData? latestEntry;
  final ValueChanged<RefuelingViewData>? onOpenEntry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return SingleChildScrollView(
      key: const PageStorageKey('dashboard'),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Pulpit',
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Twoje auto. Wydatki pod kontrolą.',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 24),
              _MonthlySpendingCard(hasEntries: latestEntry != null),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, constraints) {
                  const consumption = SummaryMetricCard(
                    icon: Icons.speed_rounded,
                    title: 'Średnie spalanie',
                    unit: 'l/100 km',
                  );
                  const cost = SummaryMetricCard(
                    icon: Icons.route_outlined,
                    title: 'Koszt 100 km',
                    unit: 'zł / 100 km',
                  );
                  final largeText =
                      MediaQuery.textScalerOf(context).scale(14) > 19;

                  if (constraints.maxWidth < 340 || largeText) {
                    return const Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [consumption, SizedBox(height: 12), cost],
                    );
                  }
                  return const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: consumption),
                      SizedBox(width: 12),
                      Expanded(child: cost),
                    ],
                  );
                },
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 18,
                    color: colors.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      latestEntry != null
                          ? 'Obliczenia spalania i kosztu 100 km będą dostępne wkrótce.'
                          : 'Do obliczenia spalania i kosztu 100 km potrzebne są '
                                'co najmniej dwa pełne tankowania.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: onAddRefueling,
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add_rounded),
                    SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Dodaj tankowanie',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 4,
                children: [
                  Text(
                    'Ostatnie tankowanie',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  TextButton(
                    onPressed: onShowHistory,
                    child: const Text('Zobacz historię'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (latestEntry == null)
                const _LastRefuelingCard()
              else
                RefuelingHistoryCard(
                  entry: latestEntry!,
                  onTap: onOpenEntry != null
                      ? () => onOpenEntry!(latestEntry!)
                      : () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (context) =>
                                RefuelingDetailsScreen(entry: latestEntry!),
                          ),
                        ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MonthlySpendingCard extends StatelessWidget {
  const _MonthlySpendingCard({required this.hasEntries});

  final bool hasEntries;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final month = MaterialLocalizations.of(context)
        .formatMonthYear(DateTime.now());

    return Card(
      color: colors.primary,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: DefaultTextStyle.merge(
          style: TextStyle(color: colors.onPrimary),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Icon(
                    Icons.account_balance_wallet_outlined,
                    color: colors.onPrimary,
                    size: 22,
                  ),
                  Text(month, style: const TextStyle(fontSize: 14)),
                ],
              ),
              const SizedBox(height: 24),
              const Text(
                'Wydatki na paliwo',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 8),
              Text.rich(
                TextSpan(
                  text: hasEntries ? '—' : '0,00',
                  style: const TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.w700,
                  ),
                  children: const [
                    TextSpan(
                      text: ' zł',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                hasEntries
                    ? 'Podsumowanie wydatków będzie dostępne wkrótce.'
                    : 'Brak tankowań w tym miesiącu',
                style: const TextStyle(fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LastRefuelingCard extends StatelessWidget {
  const _LastRefuelingCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: colors.secondaryContainer,
              child: Icon(
                Icons.local_gas_station_outlined,
                color: colors.onSecondaryContainer,
                size: 26,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Jeszcze bez tankowań',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Dodaj pierwszy wpis i zacznij śledzić wydatki na paliwo.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
