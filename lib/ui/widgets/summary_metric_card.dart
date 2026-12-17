// tutaj jest wspólna karta do pokazywania wyników na pulpicie i w statystykach

import 'package:flutter/material.dart';

class SummaryMetricCard extends StatelessWidget {
  const SummaryMetricCard({
    required this.icon,
    required this.title,
    required this.unit,
    this.value,
    super.key,
  });

  final IconData icon;
  final String title;
  final String unit;
  final String? value;

  // pokazuje nazwę pomiaru i wynik wraz z jednostką
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: colors.primary, size: 24),
            const SizedBox(height: 16),
            Text(
              title,
              style: theme.textTheme.labelLarge?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Semantics(
              label: value ?? 'Brak danych',
              excludeSemantics: true,
              child: Text(
                value ?? '—',
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              unit,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
