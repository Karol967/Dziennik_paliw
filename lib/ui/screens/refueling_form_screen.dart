import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import '../../logic/refueling_input.dart';
import '../../logic/fuel_statistics.dart';
import '../../logic/refueling_validation.dart';
import '../../models/fuel_type.dart';
import '../../models/refueling.dart';
import '../../services/location_service.dart';
import '../../services/geocoding_service.dart';
import '../controllers/location_controller.dart';
import '../widgets/refueling_location_section.dart';

import '../forms/refueling_form_values.dart';
import '../widgets/form_picker_button.dart';
import '../widgets/refueling_form_previews.dart';
import '../widgets/refueling_form_section.dart';
import '../widgets/refueling_number_field.dart';

class RefuelingFormScreen extends StatefulWidget {
  const RefuelingFormScreen({
    this.initialValues,
    this.initialEntry,
    this.onSave,
    this.locationService,
    this.geocodingService,
    this.geocodingCache,
    super.key,
  });

  final RefuelingFormValues? initialValues;
  final Refueling? initialEntry;
  final Future<void> Function(Refueling)? onSave;
  final LocationService? locationService;
  final GeocodingService? geocodingService;
  final GeocodingCache? geocodingCache;

  @override
  State<RefuelingFormScreen> createState() => _RefuelingFormScreenState();
}

class _RefuelingFormScreenState extends State<RefuelingFormScreen>
    with WidgetsBindingObserver {
  late DateTime _dateTime;
  late FuelOption _fuel;
  late bool _fullTank;
  late final TextEditingController _odometer;
  late final TextEditingController _liters;
  late final TextEditingController _price;
  late final TextEditingController _station;
  late final TextEditingController _note;
  final _formKey = GlobalKey<FormState>();
  bool _submitted = false;
  bool _saving = false;
  String? _saveError;
  String? _odometerError;
  late final List<Object?> _baseline;
  late final LocationController _location;
  bool _allowPop = false;
  bool _confirmingLeave = false;

  bool get _isEditing =>
      widget.initialEntry != null || widget.initialValues != null;
  List<Object?> get _snapshot => [
    _dateTime,
    _fuel,
    _fullTank,
    _odometer.text,
    _liters.text,
    _price.text,
    _station.text,
    _note.text,
    _location.fix?.latitude,
    _location.fix?.longitude,
    _location.address,
  ];
  bool get _dirty => !listEquals(_baseline, _snapshot);

  BigInt? get _previewCost {
    try {
      return FuelStatistics.costGroszForUnits(
        volumeMl: RefuelingInput.parseLiters(_liters.text),
        pricePerLiterGrosz: RefuelingInput.parsePrice(_price.text),
      );
    } on FormatException {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    final values =
        (widget.initialEntry == null
            ? widget.initialValues
            : RefuelingFormValues.fromModel(widget.initialEntry!)) ??
        RefuelingFormValues(dateTime: DateTime.now());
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
    _location = LocationController(
      widget.locationService ?? GeolocatorLocationService(),
      latitude: widget.initialEntry?.latitude,
      longitude: widget.initialEntry?.longitude,
      address: widget.initialEntry?.locationAddress,
      geocodingService: widget.geocodingService,
      geocodingCache: widget.geocodingCache,
    )..addListener(_onLocationChanged);
    WidgetsBinding.instance.addObserver(this);
    _baseline = _snapshot;
    _odometer.addListener(_clearOdometerError);
  }

  void _clearOdometerError() {
    if (_odometerError != null) setState(() => _odometerError = null);
  }

  void _onLocationChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // inactive występuje także przy systemowym pytaniu o uprawnienie.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      unawaited(_location.cancel());
    }
  }

  Future<void> _requestLeave() async {
    if (_saving || _confirmingLeave) return;
    _confirmingLeave = true;
    try {
      await _location.cancel(showMessage: false);
      if (!mounted || _saving) return;
      if (_dirty) {
        final discard = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            scrollable: true,
            title: const Text('Niezapisane zmiany'),
            content: const Text('Czy odrzucić wprowadzone zmiany?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Kontynuuj edycję'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Odrzuć zmiany'),
              ),
            ],
          ),
        );
        if (!mounted || discard != true) return;
      }
      if (mounted) {
        setState(() => _allowPop = true);
        Navigator.of(context).pop();
      }
    } finally {
      _confirmingLeave = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _location.removeListener(_onLocationChanged);
    _location.dispose();
    for (final controller in [_odometer, _liters, _price, _station, _note]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _dismissKeyboard() => FocusManager.instance.primaryFocus?.unfocus();

  Future<void> _save() async {
    if (_saving || widget.onSave == null) return;
    setState(() {
      _submitted = true;
      _saveError = null;
      _odometerError = null;
    });
    final invalid = _formKey.currentState!.validateGranularly();
    if (invalid.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && invalid.first.mounted) {
          Scrollable.ensureVisible(
            invalid.first.context,
            alignment: 0.15,
            duration: const Duration(milliseconds: 250),
          );
        }
      });
      return;
    }
    _dismissKeyboard();
    setState(() => _saving = true);
    try {
      await _location.cancel(showMessage: false);
      if (!mounted) return;
      final entry = RefuelingInput.parse(
        dateTime: _dateTime,
        odometer: _odometer.text,
        liters: _liters.text,
        price: _price.text,
        fuel: switch (_fuel) {
          FuelOption.gasoline => FuelType.petrol,
          FuelOption.diesel => FuelType.diesel,
          FuelOption.lpg => FuelType.lpg,
        },
        fullTank: _fullTank,
        station: _station.text,
        note: _note.text,
        original: widget.initialEntry,
        replaceLocation: true,
        latitude: _location.fix?.latitude,
        longitude: _location.fix?.longitude,
        locationAddress: _location.address,
      );
      await widget.onSave!(entry);
      if (mounted) {
        setState(() => _allowPop = true);
        Navigator.of(context).pop();
      }
    } on RefuelingValidationException catch (error) {
      if (mounted) {
        setState(() => _odometerError = error.message);
        final invalid = _formKey.currentState!.validateGranularly();
        if (invalid.isNotEmpty) {
          await Scrollable.ensureVisible(
            invalid.first.context,
            alignment: 0.15,
          );
        }
      }
    } on MissingRefuelingException catch (error) {
      if (mounted) setState(() => _saveError = error.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _saveError = 'Nie udało się zapisać tankowania. Dane pozostają w formularzu. Spróbuj ponownie.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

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
      _odometerError = null;
      _dateTime = DateTime(
        selected.year,
        selected.month,
        selected.day,
        _dateTime.hour,
        _dateTime.minute,
      );
    });
    if (_submitted) _formKey.currentState?.validate();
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
      _odometerError = null;
      _dateTime = DateTime(
        _dateTime.year,
        _dateTime.month,
        _dateTime.day,
        selected.hour,
        selected.minute,
      );
    });
    if (_submitted) _formKey.currentState?.validate();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final localizations = MaterialLocalizations.of(context);

    return PopScope(
      canPop: !_saving && (!_dirty || _allowPop),
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _requestLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !_saving,
          leading: _saving ? null : BackButton(onPressed: _requestLeave),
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
                child: AbsorbPointer(
                  absorbing: _saving,
                  child: Form(
                    key: _formKey,
                    onChanged: () => setState(() {}),
                    autovalidateMode: _submitted
                        ? AutovalidateMode.onUserInteraction
                        : AutovalidateMode.disabled,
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
                              FormField<DateTime>(
                                initialValue: _dateTime,
                                validator: (_) => RefuelingInput.dateError(
                                  _dateTime,
                                  offsetMinutes:
                                      widget.initialEntry?.utcOffsetMinutes,
                                ),
                                builder: (field) => Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    AdaptiveFormRow(
                                      first: FormPickerButton(
                                        key: const ValueKey('refueling-date'),
                                        label: 'Data',
                                        value: localizations.formatCompactDate(
                                          _dateTime,
                                        ),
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
                                    if (field.hasError)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 8),
                                        child: Text(
                                          field.errorText!,
                                          style: TextStyle(
                                            color: theme.colorScheme.error,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 20),
                              RefuelingNumberField(
                                key: const ValueKey('odometer'),
                                controller: _odometer,
                                label: 'Przebieg',
                                unit: 'km',
                                decimal: false,
                                validator: (value) =>
                                    RefuelingInput.numberError(
                                      value,
                                      RefuelingInput.parseOdometer,
                                    ) ??
                                    _odometerError,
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
                                  if (fuel != null) {
                                    setState(() => _fuel = fuel);
                                  }
                                },
                              ),
                              const SizedBox(height: 20),
                              AdaptiveFormRow(
                                first: RefuelingNumberField(
                                  key: const ValueKey('liters'),
                                  controller: _liters,
                                  label: 'Ilość paliwa',
                                  unit: 'l',
                                  validator: (value) =>
                                      RefuelingInput.numberError(
                                        value,
                                        RefuelingInput.parseLiters,
                                      ),
                                ),
                                second: RefuelingNumberField(
                                  key: const ValueKey('price-per-liter'),
                                  controller: _price,
                                  label: 'Cena za litr',
                                  unit: 'PLN/l',
                                  validator: (value) =>
                                      RefuelingInput.numberError(
                                        value,
                                        RefuelingInput.parsePrice,
                                      ),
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
                        RefuelingCostPreview(
                          key: const ValueKey('form-total-cost'),
                          costGrosz: _previewCost,
                        ),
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
                                textCapitalization:
                                    TextCapitalization.sentences,
                                onTapOutside: (_) => _dismissKeyboard(),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        RefuelingLocationSection(controller: _location),
                        const SizedBox(height: 24),
                        if (_saveError != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: Semantics(
                              liveRegion: true,
                              child: Text(
                                _saveError!,
                                style: TextStyle(
                                  color: theme.colorScheme.error,
                                ),
                              ),
                            ),
                          ),
                        FilledButton(
                          onPressed: _saving || widget.onSave == null
                              ? null
                              : _save,
                          child: Text(
                            _saving
                                ? 'Zapisywanie…'
                                : _isEditing
                                ? 'Zapisz zmiany'
                                : 'Zapisz tankowanie',
                            textAlign: TextAlign.center,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (widget.onSave == null)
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
        ),
      ),
    );
  }
}
