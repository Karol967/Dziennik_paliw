import 'package:flutter/material.dart';

import '../forms/refueling_form_values.dart';
import '../widgets/form_picker_button.dart';
import '../widgets/refueling_form_previews.dart';
import '../widgets/refueling_form_section.dart';
import '../widgets/refueling_number_field.dart';

class RefuelingFormScreen extends StatefulWidget {
  const RefuelingFormScreen({this.initialValues, super.key});

  final RefuelingFormValues? initialValues;

  @override
  State<RefuelingFormScreen> createState() => _RefuelingFormScreenState();
}

class _RefuelingFormScreenState extends State<RefuelingFormScreen> {
  late DateTime _dateTime;
  late FuelOption _fuel;
  late bool _fullTank;
  late final TextEditingController _odometer;
  late final TextEditingController _liters;
  late final TextEditingController _price;
  late final TextEditingController _station;
  late final TextEditingController _note;

  bool get _isEditing => widget.initialValues != null;

  @override
  void initState() {
    super.initState();
    final values =
        widget.initialValues ?? RefuelingFormValues(dateTime: DateTime.now());
    _dateTime = values.dateTime;
    _fuel = values.fuel;
    _fullTank = values.fullTank;
    _odometer = TextEditingController(text: values.odometer);
    _liters = TextEditingController(text: values.liters.replaceAll('.', ','));
    _price = TextEditingController(
      text: values.pricePerLiter.replaceAll('.', ','),
    );
    _station = TextEditingController(text: values.station);
    _note = TextEditingController(text: values.note);
  }

  @override
  void dispose() {
    for (final controller in [_odometer, _liters, _price, _station, _note]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _dismissKeyboard() => FocusManager.instance.primaryFocus?.unfocus();

  Future<void> _pickDate() async {
    _dismissKeyboard();
    final now = DateTime.now();
    final firstYear = _dateTime.year < 1970 ? _dateTime.year : 1970;
    final lastYear = _dateTime.year > now.year ? _dateTime.year : now.year;
    final selected = await showDatePicker(
      context: context,
      initialDate: _dateTime,
      firstDate: DateTime(firstYear),
      lastDate: DateTime(lastYear, 12, 31),
      helpText: 'Data tankowania',
    );
    if (!mounted || selected == null) return;
    setState(() {
      _dateTime = DateTime(
        selected.year,
        selected.month,
        selected.day,
        _dateTime.hour,
        _dateTime.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    _dismissKeyboard();
    final selected = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_dateTime),
      helpText: 'Godzina tankowania',
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (!mounted || selected == null) return;
    setState(() {
      _dateTime = DateTime(
        _dateTime.year,
        _dateTime.month,
        _dateTime.day,
        selected.hour,
        selected.minute,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final localizations = MaterialLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edytuj tankowanie' : 'Dodaj tankowanie'),
        actions: [
          if (MediaQuery.viewInsetsOf(context).bottom > 0)
            IconButton(
              onPressed: _dismissKeyboard,
              tooltip: 'Ukryj klawiaturę',
              icon: const Icon(Icons.keyboard_hide_outlined),
            ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          key: const PageStorageKey('refueling-form'),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Form(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Dane tankowania',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Wpisz szczegóły wizyty na stacji.',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 24),
                    RefuelingFormSection(
                      title: 'Data i przebieg',
                      icon: Icons.calendar_today_outlined,
                      child: Column(
                        children: [
                          AdaptiveFormRow(
                            first: FormPickerButton(
                              key: const ValueKey('refueling-date'),
                              label: 'Data',
                              value: localizations.formatCompactDate(_dateTime),
                              icon: Icons.calendar_today_outlined,
                              onPressed: _pickDate,
                            ),
                            second: FormPickerButton(
                              key: const ValueKey('refueling-time'),
                              label: 'Godzina',
                              value: localizations.formatTimeOfDay(
                                TimeOfDay.fromDateTime(_dateTime),
                                alwaysUse24HourFormat: true,
                              ),
                              icon: Icons.schedule_outlined,
                              onPressed: _pickTime,
                            ),
                          ),
                          const SizedBox(height: 20),
                          RefuelingNumberField(
                            key: const ValueKey('odometer'),
                            controller: _odometer,
                            label: 'Przebieg',
                            unit: 'km',
                            decimal: false,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    RefuelingFormSection(
                      title: 'Paliwo',
                      icon: Icons.local_gas_station_outlined,
                      child: Column(
                        children: [
                          DropdownButtonFormField<FuelOption>(
                            key: const ValueKey('fuel-type'),
                            initialValue: _fuel,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Rodzaj paliwa',
                            ),
                            items: [
                              for (final fuel in FuelOption.values)
                                DropdownMenuItem(
                                  value: fuel,
                                  child: Text(fuel.label),
                                ),
                            ],
                            onChanged: (fuel) {
                              if (fuel != null) setState(() => _fuel = fuel);
                            },
                          ),
                          const SizedBox(height: 20),
                          AdaptiveFormRow(
                            first: RefuelingNumberField(
                              key: const ValueKey('liters'),
                              controller: _liters,
                              label: 'Ilość paliwa',
                              unit: 'l',
                            ),
                            second: RefuelingNumberField(
                              key: const ValueKey('price-per-liter'),
                              controller: _price,
                              label: 'Cena za litr',
                              unit: 'PLN/l',
                            ),
                          ),
                          const SizedBox(height: 12),
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Tankowanie do pełna'),
                            subtitle: const Text(
                              'Pomaga poprawnie obliczać średnie spalanie.',
                            ),
                            value: _fullTank,
                            onChanged: (value) =>
                                setState(() => _fullTank = value),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    const RefuelingCostPreview(),
                    const SizedBox(height: 16),
                    RefuelingFormSection(
                      title: 'Informacje dodatkowe',
                      icon: Icons.notes_rounded,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Te pola możesz pozostawić puste.',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 20),
                          TextFormField(
                            key: const ValueKey('station'),
                            controller: _station,
                            decoration: const InputDecoration(
                              labelText: 'Nazwa stacji',
                            ),
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            onTapOutside: (_) => _dismissKeyboard(),
                            onFieldSubmitted: (_) =>
                                FocusScope.of(context).nextFocus(),
                          ),
                          const SizedBox(height: 20),
                          TextFormField(
                            key: const ValueKey('note'),
                            controller: _note,
                            decoration: const InputDecoration(
                              labelText: 'Notatka',
                              alignLabelWithHint: true,
                            ),
                            minLines: 3,
                            maxLines: 5,
                            keyboardType: TextInputType.multiline,
                            textCapitalization: TextCapitalization.sentences,
                            onTapOutside: (_) => _dismissKeyboard(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    const RefuelingLocationPreview(),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: null,
                      child: Text(
                        _isEditing ? 'Zapisz zmiany' : 'Zapisz tankowanie',
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Zapisywanie tankowań jest jeszcze niedostępne.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
