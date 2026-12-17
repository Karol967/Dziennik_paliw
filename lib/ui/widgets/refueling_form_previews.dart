// tutaj pokazujemy podgląd kosztu w formularzu tankowania

import 'package:flutter/material.dart';

import '../view_data/statistics_presentation.dart';

class RefuelingCostPreview extends StatelessWidget {
  const RefuelingCostPreview({this.costGrosz, super.key});
  final BigInt? costGrosz;

  // pokazuje obliczoną kwotę albo pustą wartość zanim uzupełnimy pola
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
