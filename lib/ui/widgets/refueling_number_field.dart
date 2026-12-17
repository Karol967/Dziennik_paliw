// tutaj mamy wspólny wygląd pola do wpisywania liczb w formularzu

import 'package:flutter/material.dart';

import '../forms/decimal_input_formatter.dart';

class RefuelingNumberField extends StatelessWidget {
  const RefuelingNumberField({
    required this.controller,
    required this.label,
    required this.unit,
    this.decimal = true,
    this.validator,
    super.key,
  });

  final TextEditingController controller;
  final String label;
  final String unit;
  final bool decimal;
  final String? Function(String?)? validator;

  // ustawia klawiaturę numeryczną i sprawdzanie wpisanej wartości
  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        suffixText: unit,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        errorMaxLines: 3,
      ),
      keyboardType: TextInputType.numberWithOptions(decimal: decimal),
      textInputAction: TextInputAction.next,
      inputFormatters: decimal ? [DecimalInputFormatter()] : null,
      onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
      onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
    );
  }
}
