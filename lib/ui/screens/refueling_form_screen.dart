// tutaj dodajemy albo edytujemy tankowanie razem z opcjonalną lokalizacją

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

// jeden ekran obsługuje nowe tankowanie i zmianę zapisanego wpisu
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
  // przy edycji dostajemy tu zapisane tankowanie
  final Refueling? initialEntry;
  // ekran który nas otwiera decyduje jak zapisać gotowy wpis
  final Future<void> Function(Refueling)? onSave;
  // możemy podmienić usługi pozycji i adresów na potrzeby testów
  final LocationService? locationService;
  final GeocodingService? geocodingService;
  final GeocodingCache? geocodingCache;

  @override
  State<RefuelingFormScreen> createState() => _RefuelingFormScreenState();
}

// tu trzymamy to co użytkownik wpisał i stan zapisu
class _RefuelingFormScreenState extends State<RefuelingFormScreen>
    with WidgetsBindingObserver {
  late DateTime _dateTime;
  late FuelOption _fuel;
  late bool _fullTank;
  // te obiekty trzymają tekst wpisany do poszczególnych pól
  late final TextEditingController _odometer;
  late final TextEditingController _liters;
  late final TextEditingController _price;
  late final TextEditingController _station;
  late final TextEditingController _note;
  // klucz pozwala sprawdzić wszystkie pola naraz
  final _formKey = GlobalKey<FormState>();
  // po pierwszej próbie zapisu zaczynamy sprawdzać pola także podczas edycji
  bool _submitted = false;
  // flaga blokuje kolejne kliknięcia w trakcie zapisu
  bool _saving = false;
  // tu jest komunikat o problemie z całym zapisem
  String? _saveError;
  // ten błąd pokazujemy bezpośrednio przy przebiegu
  String? _odometerError;
  // tu zachowujemy wartości z chwili otwarcia
  late final List<Object?> _baseline;
  late final LocationController _location;
  // po zapisie lub potwierdzeniu wyjścia pozwalamy zamknąć formularz
  bool _allowPop = false;
  // pilnujemy żeby pojawiło się najwyżej jedno okno potwierdzenia
  bool _confirmingLeave = false;

  // dane początkowe oznaczają że formularz działa w trybie edycji
  bool get _isEditing =>
      widget.initialEntry != null || widget.initialValues != null;
  // zbieramy bieżące wartości żeby wykryć zmiany także w lokalizacji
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
  // różnica względem otwarcia oznacza niezapisane zmiany
  bool get _dirty => !listEquals(_baseline, _snapshot);

  // liczy podgląd kosztu z bieżącej ilości i ceny
  BigInt? get _previewCost {
    try {
      // mnożymy ilość paliwa przez cenę z formularza
      return FuelStatistics.costGroszForUnits(
        // przed liczeniem zamieniamy litry na mililitry a cenę na grosze
        volumeMl: RefuelingInput.parseLiters(_liters.text),
        pricePerLiterGrosz: RefuelingInput.parsePrice(_price.text),
      );
    } on FormatException {
      // gdy któregoś pola brakuje albo jest błędne podgląd zostaje pusty
      return null;
    }
  }

  // wypełnia pola startowe i podłącza obsługę lokalizacji
  @override
  void initState() {
    super.initState();
    // bierzemy dane początkowe jeśli są dostępne albo zaczynamy od aktualnej daty
    final values =
        (widget.initialEntry == null
            ? widget.initialValues
            : RefuelingFormValues.fromModel(widget.initialEntry!)) ??
        RefuelingFormValues(dateTime: DateTime.now());
    // ustawiamy datę paliwo i stan przełącznika pełnego baku
    _dateTime = values.dateTime;
    _fuel = values.fuel;
    _fullTank = values.fullTank;
    // uzupełniamy pola tekstem początkowym
    _odometer = TextEditingController(text: values.odometer);
    // ilość i cenę pokazujemy z polskim przecinkiem
    _liters = TextEditingController(text: values.liters.replaceAll('.', ','));
    _price = TextEditingController(
      text: values.pricePerLiter.replaceAll('.', ','),
    );
    _station = TextEditingController(text: values.station);
    _note = TextEditingController(text: values.note);
    // przy edycji przywracamy pozycję i adres ze starego wpisu
    _location = LocationController(
      widget.locationService ?? GeolocatorLocationService(),
      latitude: widget.initialEntry?.latitude,
      longitude: widget.initialEntry?.longitude,
      address: widget.initialEntry?.locationAddress,
      geocodingService: widget.geocodingService,
      // wcześniej pobrane adresy mogą być dostępne w pamięci
      geocodingCache: widget.geocodingCache,
    )..addListener(_onLocationChanged);
    // zaczynamy reagować na przejście aplikacji w tło
    WidgetsBinding.instance.addObserver(this);
    // zapamiętujemy stan formularza zaraz po wypełnieniu
    _baseline = _snapshot;
    // zmiana tekstu w przebiegu usuwa stary komunikat
    _odometer.addListener(_clearOdometerError);
  }

  // czyści błąd przebiegu po zmianie wartości w polu
  void _clearOdometerError() {
    if (_odometerError != null) setState(() => _odometerError = null);
  }

  // przerysowuje formularz gdy zmienia się pozycja lub adres
  void _onLocationChanged() {
    if (mounted) setState(() {});
  }

  // przerywa pobieranie lokalizacji gdy aplikacja przechodzi w tło
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // samo pytanie systemu o zgodę też może na chwilę zmienić stan aplikacji
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      // kończymy pobieranie zarówno pozycji jak i adresu
      unawaited(_location.cancel());
    }
  }

  // pyta czy porzucić niezapisane zmiany przed wyjściem
  Future<void> _requestLeave() async {
    // blokujemy wyjście przy zapisie lub przy otwartym pytaniu
    if (_saving || _confirmingLeave) return;
    // od tej chwili druga próba wyjścia niczego nie otworzy
    _confirmingLeave = true;
    try {
      // przed wyjściem przerywamy szukanie pozycji i adresu
      await _location.cancel(showMessage: false);
      // po czekaniu sprawdzamy czy nadal można zamknąć formularz
      if (!mounted || _saving) return;
      // pytanie pokazujemy tylko jeśli coś się zmieniło
      if (_dirty) {
        final discard = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            scrollable: true,
            title: const Text('Niezapisane zmiany'),
            content: const Text('Czy odrzucić wprowadzone zmiany?'),
            actions: [
              TextButton(
                // ta odpowiedź pozwala wrócić do edycji
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Kontynuuj edycję'),
              ),
              FilledButton(
                // ta odpowiedź pozwala porzucić zmiany
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Odrzuć zmiany'),
              ),
            ],
          ),
        );
        // zamknięcie pytania bez potwierdzenia zostawia formularz otwarty
        if (!mounted || discard != true) return;
      }
      if (mounted) {
        // po decyzji pozwalamy przejść wstecz
        setState(() => _allowPop = true);
        Navigator.of(context).pop();
      }
    } finally {
      // po zamknięciu pytania można znów poprosić o wyjście
      _confirmingLeave = false;
    }
  }

  // zwalnia pola i zamyka obsługę lokalizacji przy wyjściu
  @override
  void dispose() {
    // zamknięty formularz przestaje słuchać zmian stanu aplikacji
    WidgetsBinding.instance.removeObserver(this);
    _location.removeListener(_onLocationChanged);
    // sprzątamy po pobieraniu lokalizacji
    _location.dispose();
    // zwalniamy obiekty które przechowywały tekst pól
    for (final controller in [_odometer, _liters, _price, _station, _note]) {
      controller.dispose();
    }
    super.dispose();
  }

  // chowa klawiaturę
  void _dismissKeyboard() => FocusManager.instance.primaryFocus?.unfocus();

  // sprawdza pola i zapisuje tankowanie albo pokazuje błąd
  Future<void> _save() async {
    // zapis uruchamiamy tylko raz i tylko gdy mamy funkcję do zapisania wpisu
    if (_saving || widget.onSave == null) return;
    setState(() {
      // pierwsza próba włącza dalsze sprawdzanie pól podczas wpisywania
      _submitted = true;
      // czyścimy błędy z poprzedniej próby
      _saveError = null;
      _odometerError = null;
    });
    // jeśli pole jest błędne przewijamy formularz do pierwszego błędu
    final invalid = _formKey.currentState!.validateGranularly();
    if (invalid.isNotEmpty) {
      // czekamy na narysowanie komunikatów zanim przewiniemy ekran
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // przewijamy tylko jeśli ekran i błędne pole nadal istnieją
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
    // na czas zapisu blokujemy pola oraz przycisk zapisu
    setState(() => _saving = true);
    try {
      // przerywamy pobieranie żeby pozycja nie zmieniła się w trakcie zapisu
      await _location.cancel(showMessage: false);
      // jeśli formularz w międzyczasie zniknął kończymy tę operację
      if (!mounted) return;
      // zamieniamy wartości z pól na jeden obiekt tankowania
      final entry = RefuelingInput.parse(
        dateTime: _dateTime,
        odometer: _odometer.text,
        liters: _liters.text,
        price: _price.text,
        // tłumaczymy wybór z listy na rodzaj paliwa zapisywany w bazie
        fuel: switch (_fuel) {
          FuelOption.gasoline => FuelType.petrol,
          FuelOption.diesel => FuelType.diesel,
          FuelOption.lpg => FuelType.lpg,
        },
        fullTank: _fullTank,
        station: _station.text,
        note: _note.text,
        // przy edycji zachowujemy id i strefę czasu poprzedniego wpisu
        original: widget.initialEntry,
        // zapisujemy aktualną pozycję i adres także po ich usunięciu
        replaceLocation: true,
        latitude: _location.fix?.latitude,
        longitude: _location.fix?.longitude,
        locationAddress: _location.address,
      );
      // tu zapisujemy nowy wpis albo zmiany w istniejącym
      await widget.onSave!(entry);
      if (mounted) {
        // po udanym zapisie możemy wrócić do poprzedniego ekranu
        setState(() => _allowPop = true);
        Navigator.of(context).pop();
      }
    } on RefuelingValidationException catch (error) {
      // tu trafia problem z kolejnością przebiegu
      if (mounted) {
        // pokazujemy ten błąd przy polu przebiegu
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
      // przy edycji zapisany wcześniej wpis mógł już zniknąć
      if (mounted) setState(() => _saveError = error.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _saveError = 'Nie udało się zapisać tankowania. Dane pozostają w formularzu. Spróbuj ponownie.',
        );
      }
    } finally {
      // po próbie zapisu znów odblokowujemy formularz jeśli nadal jest otwarty
      if (mounted) setState(() => _saving = false);
    }
  }

  // pozwala wybrać dzień tankowania
  Future<void> _pickDate() async {
    _dismissKeyboard();
    final now = DateTime.now();
    // zakres kalendarza obejmuje też rok starszego edytowanego wpisu
    final firstYear = _dateTime.year < 1970 ? _dateTime.year : 1970;
    // górny koniec zakresu to koniec bieżącego roku lub roku wpisu
    final lastYear = _dateTime.year > now.year ? _dateTime.year : now.year;
    final selected = await showDatePicker(
      context: context,
      initialDate: _dateTime,
      firstDate: DateTime(firstYear),
      lastDate: DateTime(lastYear, 12, 31),
      helpText: 'Data tankowania',
    );
    // po anulowaniu zostawiamy poprzednią datę
    if (!mounted || selected == null) return;
    setState(() {
      _odometerError = null;
      _dateTime = DateTime(
        // podmieniamy dzień miesiąc i rok ale zostawiamy godzinę
        selected.year,
        selected.month,
        selected.day,
        _dateTime.hour,
        _dateTime.minute,
      );
    });
    // po zmianie daty ponownie sprawdzamy pola jeśli była już próba zapisu
    if (_submitted) _formKey.currentState?.validate();
  }

  // pozwala wybrać godzinę tankowania
  Future<void> _pickTime() async {
    _dismissKeyboard();
    final selected = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_dateTime),
      helpText: 'Godzina tankowania',
      builder: (context, child) => MediaQuery(
        // w oknie wyboru używamy formatu dwudziestoczterogodzinnego
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    // po anulowaniu zostawiamy poprzednią godzinę
    if (!mounted || selected == null) return;
    setState(() {
      _odometerError = null;
      _dateTime = DateTime(
        _dateTime.year,
        _dateTime.month,
        _dateTime.day,
        // podmieniamy godzinę i minuty zachowując dzień
        selected.hour,
        selected.minute,
      );
    });
    if (_submitted) _formKey.currentState?.validate();
  }

  // układa pola formularza i pokazuje podgląd kosztu
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final localizations = MaterialLocalizations.of(context);

    return PopScope(
      // zapis blokuje wyjście a niezapisane zmiany wymagają potwierdzenia
      canPop: !_saving && (!_dirty || _allowPop),
      onPopInvokedWithResult: (didPop, result) {
        // jeśli cofnięcie zostało zatrzymane uruchamiamy obsługę wyjścia
        if (!didPop) _requestLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !_saving,
          leading: _saving ? null : BackButton(onPressed: _requestLeave),
          // tytuł pokazuje czy zmieniamy wpis czy dodajemy nowy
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
            // przeciągnięcie formularza chowa klawiaturę
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: AbsorbPointer(
                  // pola nie reagują na dotyk gdy trwa zapis
                  absorbing: _saving,
                  child: Form(
                    key: _formKey,
                    // po wpisaniu tekstu można odświeżyć podgląd kosztu i stan zmian
                    onChanged: () => setState(() {}),
                    // komunikaty sprawdzamy na bieżąco od pierwszej próby zapisu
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
                                // sprawdzamy datę i używamy zapisanego przesunięcia czasu przy edycji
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
                                    // tu trafia też błąd kolejności tankowań sprawdzany przy zapisie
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
                                  // opcje listy bierzemy z dostępnych rodzajów paliwa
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
                                // pełny bak jest punktem odniesienia przy obliczaniu spalania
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
                          // podgląd przelicza kwotę na podstawie bieżących pól
                          costGrosz: _previewCost,
                        ),
                        const SizedBox(height: 16),
                        RefuelingFormSection(
                          // stacja i notatka mogą zostać puste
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
                        // pozycją i adresem zajmuje się osobna część formularza
                        RefuelingLocationSection(controller: _location),
                        const SizedBox(height: 24),
                        if (_saveError != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: Semantics(
                              // czytnik ekranu może od razu odczytać nowy błąd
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
                          // przycisk jest aktywny tylko wtedy gdy można zacząć zapis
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
