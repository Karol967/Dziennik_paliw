import 'package:flutter/services.dart';

/// Pozwala wpisać liczbę dziesiętną także na klawiaturach z kropką.
/// Dopuszcza wartości w trakcie wpisywania; pełna walidacja nastąpi przy zapisie.
class DecimalInputFormatter extends TextInputFormatter {
  static final _pattern = RegExp(r'^\d*(,\d*)?$');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (!newValue.composing.isCollapsed) return newValue;

    final normalized = newValue.text.replaceAll('.', ',');
    if (!_pattern.hasMatch(normalized)) return oldValue;
    return newValue.copyWith(text: normalized);
  }
}
