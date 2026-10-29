import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../forms/decimal_input_formatter.dart';

class RefuelingNumberField extends StatelessWidget {
  const RefuelingNumberField({
    required this.controller,
    required this.label,
    required this.unit,
    this.decimal = true,
    super.key,
  });

  final TextEditingController controller;
  final String label;
  final String unit;
  final bool decimal;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        suffixText: unit,
        floatingLabelBehavior: FloatingLabelBehavior.always,
      ),
      keyboardType: TextInputType.numberWithOptions(decimal: decimal),
      textInputAction: TextInputAction.next,
      inputFormatters: [
        if (decimal)
          DecimalInputFormatter()
        else
          FilteringTextInputFormatter.digitsOnly,
      ],
      onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
      onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
    );
  }
}
