// tutaj pilnujemy co da się wpisać w pola liczbowe formularza

import 'package:flutter/services.dart';

/// liczba może być jeszcze niepełna podczas pisania a całość sprawdzamy przy zapisie
class DecimalInputFormatter extends TextInputFormatter {
  // dopuszczamy cyfry i maksymalnie jeden przecinek
  static final _pattern = RegExp(r'^\d*(,\d*)?$');

  // zamienia kropkę na przecinek i odrzuca niepasujące znaki
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    // gdy klawiatura jeszcze składa znak czekamy aż go zatwierdzi
    if (!newValue.composing.isCollapsed) return newValue;

    final normalized = newValue.text.replaceAll('.', ',');
    // jeśli nowy zapis jest błędny zostawiamy poprzednią wartość pola
    if (!_pattern.hasMatch(normalized)) return oldValue;
    // zmieniamy sam tekst i zachowujemy ustawienie kursora
    return newValue.copyWith(text: normalized);
  }
}
