import 'package:flutter/material.dart';

import '../view_data/refueling_view_data.dart';

class RefuelingDetailsScreen extends StatelessWidget {
  const RefuelingDetailsScreen({required this.entry, super.key});

  final RefuelingViewData entry;

  String _optional(String? value, String fallback) =>
      value?.trim().isNotEmpty == true ? value!.trim() : fallback;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final localizations = MaterialLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Szczegóły tankowania')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    color: colors.primaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.stationOrFuel,
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: colors.onPrimaryContainer,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Koszt tankowania',
                            style: TextStyle(color: colors.onPrimaryContainer),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${entry.cost} zł',
                            style: theme.textTheme.headlineLarge?.copyWith(
                              color: colors.onPrimaryContainer,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _DetailsSection(
                    title: 'Dane tankowania',
                    children: [
                      _DetailValue(
                        label: 'Data',
                        value: localizations.formatCompactDate(entry.dateTime),
                      ),
                      _DetailValue(
                        label: 'Godzina',
                        value: localizations.formatTimeOfDay(
                          TimeOfDay.fromDateTime(entry.dateTime),
                          alwaysUse24HourFormat: true,
                        ),
                      ),
                      _DetailValue(
                        label: 'Przebieg',
                        value: '${entry.odometer} km',
                      ),
                      _DetailValue(label: 'Rodzaj paliwa', value: entry.fuel),
                      _DetailValue(
                        label: 'Ilość paliwa',
                        value: '${entry.liters} l',
                      ),
                      _DetailValue(
                        label: 'Cena za litr',
                        value: '${entry.pricePerLiter} zł/l',
                      ),
                      _DetailValue(
                        label: 'Tankowanie do pełna',
                        value: entry.fullTank
                            ? 'Tak'
                            : 'Nie — tankowanie częściowe',
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _DetailsSection(
                    title: 'Informacje dodatkowe',
                    children: [
                      _DetailValue(
                        label: 'Nazwa stacji',
                        value: _optional(entry.station, 'Nie podano stacji'),
                      ),
                      _DetailValue(
                        label: 'Notatka',
                        value: _optional(entry.note, 'Brak notatki'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _DetailsSection(
                    title: 'Lokalizacja stacji',
                    children: [
                      _DetailValue(
                        label: 'Adres',
                        value: _optional(entry.address, 'Nie dodano adresu'),
                      ),
                      _DetailValue(
                        label: 'Szerokość geograficzna',
                        value: _optional(
                          entry.latitude,
                          'Nie zapisano współrzędnych',
                        ),
                      ),
                      _DetailValue(
                        label: 'Długość geograficzna',
                        value: _optional(
                          entry.longitude,
                          'Nie zapisano współrzędnych',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      OutlinedButton.icon(
                        onPressed: null,
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Edytuj'),
                      ),
                      OutlinedButton.icon(
                        onPressed: null,
                        icon: const Icon(Icons.delete_outline_rounded),
                        label: const Text('Usuń'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Edycja i usuwanie wpisów będą dostępne wkrótce.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailsSection extends StatelessWidget {
  const _DetailsSection({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _DetailValue extends StatelessWidget {
  const _DetailValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          Text(value, style: theme.textTheme.bodyLarge),
        ],
      ),
    );
  }
}
