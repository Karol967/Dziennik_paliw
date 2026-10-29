import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fueltrack/ui/forms/decimal_input_formatter.dart';

void main() {
  final formatter = DecimalInputFormatter();

  test('Przyjmuje polski przecinek i zamienia kropkę, zachowując kursor', () {
    for (final text in ['42,50', '42.50']) {
      final result = formatter.formatEditUpdate(
        TextEditingValue.empty,
        TextEditingValue(
          text: text,
          selection: const TextSelection.collapsed(offset: 3),
        ),
      );
      expect(result.text, '42,50');
      expect(result.selection.baseOffset, 3);
    }
  });

  test(
    'Odrzuca drugi separator i litery bez niszczenia poprzedniej wartości',
    () {
      const previous = TextEditingValue(text: '6,49');
      for (final text in ['6,4,9', '6.4.9', 'abc', '-5']) {
        expect(
          formatter.formatEditUpdate(previous, TextEditingValue(text: text)),
          previous,
        );
      }
    },
  );

  test('Pozwala wyczyścić pole i wpisać nieukończoną liczbę', () {
    for (final text in ['', ',', '12,']) {
      expect(
        formatter
            .formatEditUpdate(
              TextEditingValue.empty,
              TextEditingValue(text: text),
            )
            .text,
        text,
      );
    }
  });
}
