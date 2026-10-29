import 'package:flutter/material.dart';

import 'refueling_form_section.dart';
import '../view_data/statistics_presentation.dart';

class RefuelingCostPreview extends StatelessWidget {
  const RefuelingCostPreview({this.costGrosz, super.key});
  final BigInt? costGrosz;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Card(
      color: colors.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Całkowity koszt tankowania',
              style: theme.textTheme.titleMedium?.copyWith(
                color: colors.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 12),
            Semantics(
              label: costGrosz == null
                  ? 'Całkowity koszt: brak danych'
                  : 'Całkowity koszt: ${PolishNumbers.money(costGrosz!)} zł',
              excludeSemantics: true,
              child: Text(
                costGrosz == null
                    ? '— zł'
                    : '${PolishNumbers.money(costGrosz!)} zł',
                style: theme.textTheme.headlineLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colors.onPrimaryContainer,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              costGrosz == null
                  ? 'Podaj poprawną ilość paliwa i cenę za litr.'
                  : 'Koszt obliczony na podstawie ilości i ceny paliwa.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onPrimaryContainer,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class RefuelingLocationPreview extends StatelessWidget {
  const RefuelingLocationPreview({
    this.address,
    this.latitude,
    this.longitude,
    super.key,
  });

  final String? address;
  final double? latitude;
  final double? longitude;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final saved = address?.isNotEmpty == true || latitude != null;

    return RefuelingFormSection(
      title: 'Lokalizacja stacji',
      icon: Icons.location_on_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            saved ? 'Zapisana lokalizacja' : 'Nie dodano lokalizacji',
            style: theme.textTheme.bodyLarge,
          ),
          if (address?.isNotEmpty == true) Text(address!),
          if (latitude != null && longitude != null)
            Text(
              '${latitude.toString().replaceAll('.', ',')}, ${longitude.toString().replaceAll('.', ',')}',
            ),
          const SizedBox(height: 8),
          Text(
            saved
                ? 'Zapisana lokalizacja zostanie zachowana. Pobieranie GPS będzie dostępne wkrótce.'
                : 'Pobieranie adresu i współrzędnych GPS będzie dostępne wkrótce.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          const OutlinedButton(
            onPressed: null,
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.my_location_rounded, size: 20),
                  SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Pobierz lokalizację',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
