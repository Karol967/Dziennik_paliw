// tutaj pokazujemy wydatki i spalanie oraz pozwalamy wybrać miesiąc i paliwo

import 'package:flutter/material.dart';

import '../../logic/fuel_statistics.dart';
import '../../models/fuel_type.dart';
import '../view_data/statistics_presentation.dart';

import '../widgets/month_picker_dialog.dart';
import '../widgets/page_heading.dart';
import '../widgets/summary_metric_card.dart';

class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({
    this.statistics,
    this.defaultFuel = FuelType.petrol,
    super.key,
  });

  // ekran pobiera wyniki z tego samego obiektu którego używa pulpit
  final FuelStatistics? statistics;
  final FuelType defaultFuel;

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  // wybrany miesiąc i paliwo pamiętamy w stanie ekranu
  late DateTime _selectedMonth;
  FuelType? _selectedFuel;
  late final _emptyStatistics = FuelStatistics([]);

  // ustawia bieżący miesiąc po otwarciu statystyk
  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedMonth = DateTime(now.year, now.month);
  }

  // otwiera wybór miesiąca i odświeża wyniki po wyborze
  Future<void> _pickMonth() async {
    final month = await showDialog<DateTime>(
      context: context,
      builder: (context) => MonthPickerDialog(initialMonth: _selectedMonth),
    );
    // zamknięcie okna bez wyboru zachowuje dotychczasowy miesiąc
    if (!mounted || month == null) return;
    setState(() => _selectedMonth = month);
  }

  // dodaje tytuł sekcji statystyk
  Widget _heading(String title) => Padding(
    padding: const EdgeInsets.only(top: 28, bottom: 12),
    child: Text(
      title,
      style: Theme.of(context).textTheme.titleLarge
          ?.copyWith(fontWeight: FontWeight.w600),
    ),
  );

  // pokazuje wyniki i wyjaśnia kiedy brakuje danych do obliczeń
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final month = MaterialLocalizations.of(context)
        .formatMonthYear(_selectedMonth);
    final statistics = widget.statistics ?? _emptyStatistics;
    // sumy ogólne obejmują całą historię zakupów
    final totals = statistics.totals;
    // wydatki miesięczne liczymy osobno dla roku i miesiąca
    final monthly = statistics.monthlyTotals(
      year: _selectedMonth.year,
      month: _selectedMonth.month,
    );
    // na początku używamy paliwa podanego przez główny widok
    final fuel = _selectedFuel ?? widget.defaultFuel;
    // wybór paliwa dotyczy tylko pomiarów spalania i kosztu jazdy
    final measurement = statistics.measurementForFuel(fuel);

    return SingleChildScrollView(
      key: const PageStorageKey('statistics'),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const PageHeading(
                title: 'Statystyki paliwa',
                subtitle: 'Wydatki i zużycie paliwa w jednym miejscu.',
              ),
              _heading('Statystyki ogólne'),
              Card(
                key: const ValueKey('statistics-total-spending'),
                color: colors.primaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.payments_outlined,
                        color: colors.onPrimaryContainer,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Łączne wydatki na paliwo',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: colors.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${PolishNumbers.money(totals.spentGrosz)} zł',
                        style: theme.textTheme.headlineLarge?.copyWith(
                          color: colors.onPrimaryContainer,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        totals.count > 0
                            ? 'Wszystkie zapisane tankowania.'
                            : 'Twój dziennik jest jeszcze pusty.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.onPrimaryContainer,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _MetricPair(
                first: SummaryMetricCard(
                  key: const ValueKey('statistics-total-volume'),
                  icon: Icons.water_drop_outlined,
                  title: 'Zatankowane paliwo',
                  value: PolishNumbers.decimal(totals.volumeMl, 3),
                  unit: 'litrów łącznie',
                ),
                second: SummaryMetricCard(
                  key: const ValueKey('statistics-total-count'),
                  icon: Icons.receipt_long_outlined,
                  title: 'Liczba tankowań',
                  value: PolishNumbers.integer(BigInt.from(totals.count)),
                  unit: 'wpisów łącznie',
                ),
              ),
              const SizedBox(height: 12),
              SummaryMetricCard(
                key: const ValueKey('statistics-weighted-price'),
                icon: Icons.price_change_outlined,
                title: 'Średnia cena za litr',
                // brak tankowań oznacza brak średniej ceny
                value: totals.weightedPricePerLiterGrosz == null
                    ? null
                    : PolishNumbers.money(
                        totals.weightedPricePerLiterGrosz!.roundHalfUp(),
                      ),
                unit: 'zł/l · średnia ważona ilością',
              ),
              _heading('Statystyki miesięczne'),
              OutlinedButton(
                key: const ValueKey('statistics-month'),
                // ten sam przycisk pokazuje obecny wybór i otwiera kalendarz miesiąca
                onPressed: _pickMonth,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.all(16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.calendar_month_outlined),
                    const SizedBox(width: 12),
                    Expanded(child: Text(month)),
                    const SizedBox(width: 8),
                    const Icon(Icons.expand_more_rounded),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _MetricPair(
                first: SummaryMetricCard(
                  key: const ValueKey('statistics-month-spending'),
                  icon: Icons.account_balance_wallet_outlined,
                  title: 'Wydatki w miesiącu',
                  // kwota w groszach jest tutaj pokazywana w złotych
                  value: PolishNumbers.money(monthly.spentGrosz),
                  unit: 'PLN',
                ),
                second: SummaryMetricCard(
                  key: const ValueKey('statistics-month-count'),
                  icon: Icons.local_gas_station_outlined,
                  title: 'Tankowania w miesiącu',
                  value: PolishNumbers.integer(BigInt.from(monthly.count)),
                  unit: 'tankowań',
                ),
              ),
              const SizedBox(height: 12),
              SummaryMetricCard(
                key: const ValueKey('statistics-month-volume'),
                icon: Icons.water_drop_outlined,
                title: 'Paliwo w miesiącu',
                // mililitry zamieniamy na litry przed pokazaniem wyniku
                value: PolishNumbers.decimal(monthly.volumeMl, 3),
                unit: 'litrów',
              ),
              const SizedBox(height: 12),
              Text(
                monthly.count > 0
                    ? 'Liczba tankowań w wybranym miesiącu: ${monthly.count}.'
                    : 'Brak tankowań w wybranym miesiącu.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              _heading('Spalanie i koszty'),
              DropdownButtonFormField<FuelType>(
                key: ValueKey('statistics-fuel-${fuel.code}'),
                initialValue: fuel,
                decoration: const InputDecoration(
                  labelText: 'Paliwo do pomiaru',
                ),
                isExpanded: true,
                items: [
                  for (final type in FuelType.values)
                    DropdownMenuItem(value: type, child: Text(fuelLabel(type))),
                ],
                // zmiana paliwa odświeża karty pomiaru
                onChanged: (value) => setState(() => _selectedFuel = value),
              ),
              const SizedBox(height: 8),
              const Text(
                'Wybór paliwa dotyczy spalania i kosztu 100 km. Sumy zakupów obejmują wszystkie paliwa.',
              ),
              const SizedBox(height: 12),
              _MetricPair(
                first: SummaryMetricCard(
                  key: const ValueKey('statistics-consumption'),
                  icon: Icons.speed_rounded,
                  title: 'Średnie spalanie',
                  unit: 'l/100 km',
                  // jeśli paliwo ma poprawny pomiar pokazujemy spalanie na sto kilometrów
                  value: PolishNumbers.consumption(
                    measurement.consumptionLitersPer100Km,
                  ),
                ),
                second: SummaryMetricCard(
                  key: const ValueKey('statistics-cost-100'),
                  icon: Icons.route_outlined,
                  title: 'Koszt 100 km',
                  unit: 'zł / 100 km',
                  // koszt jazdy jest przybliżeniem opartym na cenach dolanego paliwa
                  value: PolishNumbers.estimatedMoney(
                    measurement.estimatedCostGroszPer100Km,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline_rounded, color: colors.primary),
                      const SizedBox(height: 12),
                      Text(
                        'Jak liczymy spalanie?',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Potrzebne są co najmniej dwa pełne tankowania. '
                        'Pomiar obejmuje dystans między nimi i paliwo dolane po '
                        'pierwszym z nich, włącznie z tankowaniami częściowymi '
                        'oraz końcowym tankowaniem do pełna.',
                      ),
                      const SizedBox(height: 12),
                      Text(
                        // tekst zależy od tego jakie odcinki udało się znaleźć
                        measurementExplanation(statistics, fuel: fuel),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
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

class _MetricPair extends StatelessWidget {
  const _MetricPair({required this.first, required this.second});

  final Widget first;
  final Widget second;

  // układa dwie karty obok siebie jeśli jest na to miejsce
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // na wąskim ekranie lub przy dużym tekście układamy karty pionowo
        if (constraints.maxWidth < 340 ||
            MediaQuery.textScalerOf(context).scale(14) > 19) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [first, const SizedBox(height: 12), second],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: first),
              const SizedBox(width: 12),
              Expanded(child: second),
            ],
          ),
        );
      },
    );
  }
}
