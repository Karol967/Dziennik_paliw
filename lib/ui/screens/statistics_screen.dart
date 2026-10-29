import 'package:flutter/material.dart';

import '../widgets/month_picker_dialog.dart';
import '../widgets/page_heading.dart';
import '../widgets/summary_metric_card.dart';

class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({this.hasEntries = false, super.key});

  final bool hasEntries;

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  late DateTime _selectedMonth;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedMonth = DateTime(now.year, now.month);
  }

  Future<void> _pickMonth() async {
    final month = await showDialog<DateTime>(
      context: context,
      builder: (context) => MonthPickerDialog(initialMonth: _selectedMonth),
    );
    if (!mounted || month == null) return;
    setState(() => _selectedMonth = month);
  }

  Widget _heading(String title) => Padding(
    padding: const EdgeInsets.only(top: 28, bottom: 12),
    child: Text(
      title,
      style: Theme.of(context).textTheme.titleLarge
          ?.copyWith(fontWeight: FontWeight.w600),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final month = MaterialLocalizations.of(context)
        .formatMonthYear(_selectedMonth);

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
                        widget.hasEntries ? '— zł' : '0,00 zł',
                        style: theme.textTheme.headlineLarge?.copyWith(
                          color: colors.onPrimaryContainer,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        widget.hasEntries
                            ? 'Podsumowania będą dostępne wkrótce.'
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
                  icon: Icons.water_drop_outlined,
                  title: 'Zatankowane paliwo',
                  value: widget.hasEntries ? null : '0,00',
                  unit: 'litrów łącznie',
                ),
                second: SummaryMetricCard(
                  icon: Icons.receipt_long_outlined,
                  title: 'Liczba tankowań',
                  value: widget.hasEntries ? null : '0',
                  unit: 'wpisów łącznie',
                ),
              ),
              _heading('Statystyki miesięczne'),
              OutlinedButton(
                key: const ValueKey('statistics-month'),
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
                  icon: Icons.account_balance_wallet_outlined,
                  title: 'Wydatki w miesiącu',
                  value: widget.hasEntries ? null : '0,00',
                  unit: 'PLN',
                ),
                second: SummaryMetricCard(
                  icon: Icons.local_gas_station_outlined,
                  title: 'Tankowania w miesiącu',
                  value: widget.hasEntries ? null : '0',
                  unit: 'tankowań',
                ),
              ),
              const SizedBox(height: 12),
              Text(
                widget.hasEntries
                    ? 'Statystyki miesięczne będą dostępne wkrótce.'
                    : 'Brak tankowań w wybranym miesiącu.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              _heading('Spalanie i koszty'),
              const _MetricPair(
                first: SummaryMetricCard(
                  icon: Icons.speed_rounded,
                  title: 'Średnie spalanie',
                  unit: 'l/100 km',
                ),
                second: SummaryMetricCard(
                  icon: Icons.route_outlined,
                  title: 'Koszt 100 km',
                  unit: 'zł / 100 km',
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
                        widget.hasEntries
                            ? 'Obliczenia spalania i kosztu 100 km będą dostępne wkrótce.'
                            : 'Gdy brakuje danych, zamiast wyniku pokazujemy „—”.',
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

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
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
