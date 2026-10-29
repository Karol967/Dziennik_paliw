import 'package:flutter/material.dart';

import 'refueling_form_section.dart';

class RefuelingCostPreview extends StatelessWidget {
  const RefuelingCostPreview({super.key});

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
              label: 'Całkowity koszt: jeszcze niedostępny',
              excludeSemantics: true,
              child: Text(
                '— zł',
                style: theme.textTheme.headlineLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colors.onPrimaryContainer,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Podsumowanie kosztu będzie dostępne wkrótce.',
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
  const RefuelingLocationPreview({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return RefuelingFormSection(
      title: 'Lokalizacja stacji',
      icon: Icons.location_on_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Nie dodano lokalizacji', style: theme.textTheme.bodyLarge),
          const SizedBox(height: 8),
          Text(
            'Pobieranie adresu i współrzędnych GPS będzie dostępne wkrótce.',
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
