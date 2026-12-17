// tutaj mamy wspólny przycisk do wyboru daty lub godziny w formularzu

import 'package:flutter/material.dart';

class FormPickerButton extends StatelessWidget {
  const FormPickerButton({
    required this.label,
    required this.value,
    required this.icon,
    required this.onPressed,
    super.key,
  });

  final String label;
  final String value;
  final IconData icon;
  final VoidCallback onPressed;

  // pokazuje ikonę oraz opis i aktualnie wybraną wartość
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Text(value, style: theme.textTheme.titleSmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
