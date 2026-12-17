// tutaj pokazujemy wszystkie dane jednego tankowania oraz opcje edycji i usunięcia

import 'package:flutter/material.dart';

import '../../logic/refueling_validation.dart';
import '../../services/geocoding_service.dart';
import '../controllers/refueling_controller.dart';
import '../view_data/refueling_view_data.dart';
import '../view_data/refueling_view_mapper.dart';
import 'refueling_form_screen.dart';
import '../widgets/geocoding_attribution.dart';

class RefuelingDetailsScreen extends StatefulWidget {
  const RefuelingDetailsScreen({
    required this.entry,
    this.controller,
    this.geocodingCache,
    super.key,
  });

  final RefuelingViewData entry;
  // kontroler jest potrzebny do edycji i usunięcia
  final RefuelingController? controller;
  final GeocodingCache? geocodingCache;

  @override
  State<RefuelingDetailsScreen> createState() => _RefuelingDetailsScreenState();
}

class _RefuelingDetailsScreenState extends State<RefuelingDetailsScreen> {
  // flaga blokuje kolejne kliknięcia w trakcie usuwania
  bool _busy = false;
  String? _error;

  // otwiera formularz z danymi wybranego tankowania
  Future<void> _edit() async {
    // szukamy aktualnego modelu po id z otwartej karty
    final original = widget.controller!.findById(widget.entry.id!);
    if (original == null || _busy) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => RefuelingFormScreen(
          // formularz dostaje zapisany wpis i pokazuje jego wartości
          initialEntry: original,
          // przy zapisie edycji wywołujemy aktualizację wpisu
          onSave: widget.controller!.update,
          geocodingCache: widget.geocodingCache,
        ),
      ),
    );
  }

  // pyta o potwierdzenie i usuwa wybrany wpis
  Future<void> _delete(RefuelingViewData entry) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final localizations = MaterialLocalizations.of(context);
    // przed usunięciem pokazujemy które tankowanie zostanie skasowane
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Usunąć tankowanie?'),
        content: Text(
          '${localizations.formatCompactDate(entry.dateTime)}, '
          '${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(entry.dateTime), alwaysUse24HourFormat: true)}\n'
          '${entry.stationOrFuel} · ${entry.liters} l · ${entry.odometer} km\n\n'
          'Tej operacji nie można cofnąć.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Anuluj'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Usuń'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    // anulowanie zamyka pytanie i odblokowuje przyciski
    if (confirmed != true) {
      setState(() => _busy = false);
      return;
    }
    try {
      // po potwierdzeniu usuwamy po id przez kontroler
      await widget.controller!.delete(entry.id!);
      // po udanym usunięciu wracamy do poprzedniego widoku
      if (mounted) Navigator.of(context).pop();
    } on MissingRefuelingException catch (error) {
      // gdy wpisu już nie było pokazujemy gotowy komunikat
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Nie udało się usunąć tankowania. Spróbuj ponownie.',
        );
      }
    } finally {
      // po zakończeniu odblokowujemy ekran jeśli nadal istnieje
      if (mounted) setState(() => _busy = false);
    }
  }

  // przygotowuje ekran z aktualnymi danymi wpisu
  Widget _content() {
    var entry = widget.entry;
    final controller = widget.controller;
    if (controller != null && entry.id != null) {
      // odczytujemy najnowszą wersję tego wpisu w pamięci kontrolera
      final current = controller.findById(entry.id!);
      // gdy wpis zniknął pokazujemy informację zamiast starych danych
      if (current == null) {
        return Scaffold(
          appBar: AppBar(title: const Text('Szczegóły tankowania')),
          body: const SafeArea(
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Ten wpis już nie istnieje. Wróć do historii tankowań.',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        );
      }
      // po edycji od razu pokazujemy nową kwotę i pozostałe dane
      entry = RefuelingViewMapper.fromModel(current);
    }
    // przyciski edycji i usunięcia wymagają id i dostępu do kontrolera
    final editable = controller != null && entry.id != null && !_busy;
    return PopScope(
      // wyjście jest zablokowane podczas usuwania
      canPop: !_busy,
      child: _DetailsContent(
        entry: entry,
        onEdit: editable ? _edit : null,
        onDelete: editable ? () => _delete(entry) : null,
        busy: _busy,
        error: _error,
      ),
    );
  }

  // odświeża szczegóły gdy zmieni się dziennik
  @override
  Widget build(BuildContext context) => widget.controller == null
      ? _content()
      : ListenableBuilder(
          // po zmianie listy kontroler odświeża szczegóły
          listenable: widget.controller!,
          builder: (context, child) => _content(),
        );
}

class _DetailsContent extends StatelessWidget {
  const _DetailsContent({
    required this.entry,
    this.onEdit,
    this.onDelete,
    this.busy = false,
    this.error,
  });
  final RefuelingViewData entry;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final bool busy;
  final String? error;

  // pokazuje tekst zastępczy gdy pole jest puste
  String _optional(String? value, String fallback) =>
      value?.trim().isNotEmpty == true ? value!.trim() : fallback;

  // pokazuje koszt i pozostałe dane wybranego tankowania
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final localizations = MaterialLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Szczegóły tankowania'),
        automaticallyImplyLeading: !busy,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    color: colors.primaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.stationOrFuel,
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: colors.onPrimaryContainer,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Koszt tankowania',
                            style: TextStyle(color: colors.onPrimaryContainer),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${entry.cost} zł',
                            style: theme.textTheme.headlineLarge?.copyWith(
                              color: colors.onPrimaryContainer,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _DetailsSection(
                    title: 'Dane tankowania',
                    children: [
                      _DetailValue(
                        label: 'Data',
                        value: localizations.formatCompactDate(entry.dateTime),
                      ),
                      _DetailValue(
                        label: 'Godzina',
                        value: localizations.formatTimeOfDay(
                          TimeOfDay.fromDateTime(entry.dateTime),
                          alwaysUse24HourFormat: true,
                        ),
                      ),
                      _DetailValue(
                        label: 'Przebieg',
                        value: '${entry.odometer} km',
                      ),
                      _DetailValue(label: 'Rodzaj paliwa', value: entry.fuel),
                      _DetailValue(
                        label: 'Ilość paliwa',
                        value: '${entry.liters} l',
                      ),
                      _DetailValue(
                        label: 'Cena za litr',
                        value: '${entry.pricePerLiter} zł/l',
                      ),
                      _DetailValue(
                        label: 'Tankowanie do pełna',
                        value: entry.fullTank
                            ? 'Tak'
                            : 'Nie — tankowanie częściowe',
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _DetailsSection(
                    title: 'Informacje dodatkowe',
                    children: [
                      _DetailValue(
                        label: 'Nazwa stacji',
                        value: _optional(entry.station, 'Nie podano stacji'),
                      ),
                      _DetailValue(
                        label: 'Notatka',
                        value: _optional(entry.note, 'Brak notatki'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _DetailsSection(
                    title: 'Lokalizacja stacji',
                    children: [
                      _DetailValue(
                        label: 'Adres',
                        value: _optional(entry.address, 'Nie dodano adresu'),
                      ),
                      // informację o źródle danych pokazujemy gdy jest adres
                      if (entry.address?.trim().isNotEmpty == true)
                        const GeocodingAttribution(),
                      _DetailValue(
                        label: 'Szerokość geograficzna',
                        value: _optional(
                          entry.latitude,
                          'Nie zapisano współrzędnych',
                        ),
                      ),
                      _DetailValue(
                        label: 'Długość geograficzna',
                        value: _optional(
                          entry.longitude,
                          'Nie zapisano współrzędnych',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      OutlinedButton.icon(
                        onPressed: onEdit,
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Edytuj'),
                      ),
                      OutlinedButton.icon(
                        onPressed: onDelete,
                        icon: const Icon(Icons.delete_outline_rounded),
                        label: const Text('Usuń'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (busy) const Text('Usuwanie…'),
                  // tu pokazujemy błąd jeśli usuwanie się nie udało
                  if (error != null)
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        error!,
                        style: TextStyle(color: colors.error),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailsSection extends StatelessWidget {
  const _DetailsSection({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  // układa dane w osobnej karcie z nagłówkiem
  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _DetailValue extends StatelessWidget {
  const _DetailValue({required this.label, required this.value});

  final String label;
  final String value;

  // pokazuje nazwę i wartość pojedynczego pola
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          Text(value, style: theme.textTheme.bodyLarge),
        ],
      ),
    );
  }
}
