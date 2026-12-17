// tutaj pokazujemy skrót wydatków i spalania oraz ostatnie tankowanie

import 'package:flutter/material.dart';

import '../../logic/fuel_statistics.dart';
import '../view_data/statistics_presentation.dart';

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
    this.statistics,
    super.key,
  });

  // przyciski korzystają z funkcji przekazanych przez główny widok
  final VoidCallback onAddRefueling;
  final VoidCallback onShowHistory;
  final RefuelingViewData? latestEntry;
  final ValueChanged<RefuelingViewData>? onOpenEntry;
  final FuelStatistics? statistics;

  // układa karty pulpitu i daje dostęp do formularza oraz historii
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    // bez danych pulpit używa pustej historii
    final stats = statistics ?? FuelStatistics([]);
    final now = DateTime.now();
    // karta wydatków dotyczy bieżącego miesiąca
    final monthly = stats.monthlyTotals(year: now.year, month: now.month);

    return SingleChildScrollView(
      // zachowujemy miejsce przewinięcia po zmianie zakładki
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
              _MonthlySpendingCard(
                key: const ValueKey('dashboard-month-spending'),
                totals: monthly,
              ),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, constraints) {
                  // spalanie pokazujemy na podstawie poprawnych odcinków
                  final consumption = SummaryMetricCard(
                    key: const ValueKey('dashboard-consumption'),
                    icon: Icons.speed_rounded,
                    title: 'Średnie spalanie',
                    value: PolishNumbers.consumption(
                      stats.averageConsumptionLitersPer100Km,
                    ),
                    // nazwę paliwa dodajemy gdy jest jeden wspólny rodzaj do pomiaru
                    unit: stats.hasConsumptionData
                        ? 'l/100 km · ${fuelLabel(stats.measuredFuelTypes.single)}'
                        : 'l/100 km',
                  );
                  // koszt na sto kilometrów można oszacować też dla różnych paliw
                  final cost = SummaryMetricCard(
                    key: const ValueKey('dashboard-cost-100'),
                    icon: Icons.route_outlined,
                    title: 'Koszt 100 km',
                    unit: 'zł / 100 km',
                    value: PolishNumbers.estimatedMoney(
                      stats.estimatedCostGroszPer100Km,
                    ),
                  );
                  final largeText =
                      MediaQuery.textScalerOf(context).scale(14) > 19;

                  // węższy ekran lub większy tekst ustawia karty jedna pod drugą
                  if (constraints.maxWidth < 340 || largeText) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [consumption, SizedBox(height: 12), cost],
                    );
                  }
                  return Row(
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
                      // informacja pod kartami wyjaśnia wynik lub powód jego braku
                      measurementExplanation(stats),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              FilledButton(
                
                // otwieramy formularz nowego tankowania przez główny widok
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
                    // ten przycisk zmienia aktualną zakładkę na historię
                    onPressed: onShowHistory,
                    child: const Text('Zobacz historię'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // bez wpisów pokazujemy informację o pustym dzienniku
              if (latestEntry == null)
                const _LastRefuelingCard()
              else
                RefuelingHistoryCard(
                  entry: latestEntry!,
                  // kliknięcie ostatniego wpisu prowadzi do jego szczegółów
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
  const _MonthlySpendingCard({required this.totals, super.key});

  final RefuelingTotals totals;

  // pokazuje miesięczne wydatki i liczbę tankowań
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
                  text: PolishNumbers.money(totals.spentGrosz),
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
                totals.count > 0
                    ? 'Tankowania w tym miesiącu: ${totals.count}'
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

  // pokazuje pustą kartę gdy w dzienniku nie ma jeszcze tankowań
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
