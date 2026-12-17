// tutaj jest okno ustawień pobierania adresu ze współrzędnych

import 'package:flutter/material.dart';

import '../../services/geocoding_service.dart';
import '../../services/geocoding_settings.dart';

class GeocodingSettingsDialog extends StatefulWidget {
  const GeocodingSettingsDialog({required this.service, super.key});
  final GeocodingService service;
  @override
  State<GeocodingSettingsDialog> createState() =>
      _GeocodingSettingsDialogState();
}

class _GeocodingSettingsDialogState extends State<GeocodingSettingsDialog> {
  final _endpoint = TextEditingController();
  bool _enabled = true, _loading = true, _saving = false;
  String? _error;
  // zaczyna wczytywanie ustawień po otwarciu okna
  @override
  void initState() {
    super.initState();
    _load();
  }

  // wstawia zapisane ustawienia do pól okna
  Future<void> _load() async {
    try {
      // usługa odczytuje obecne ustawienia
      final settings = await widget.service.settings();
      if (!mounted) return;
      _endpoint.text = settings.endpoint.toString();
      _enabled = settings.enabled;
    } catch (_) {
      if (!mounted) return;
      _error = 'Nie udało się odczytać ustawień. Możesz zapisać poprawną konfigurację ponownie.';
      // po błędzie proponujemy domyślny adres i wyłączamy wyszukiwanie do ponownego zapisu
      _endpoint.text = GeocodingSettings().endpoint.toString();
      _enabled = false;
    }
    if (mounted) setState(() => _loading = false);
  }

  // sprawdza adres serwera i zapisuje zmiany
  Future<void> _save() async {
    // zapis jest możliwy dopiero po wczytaniu ustawień
    if (_saving || _loading) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      // tworzenie ustawień sprawdza adres przed zapisem
      final settings = GeocodingSettings(
        endpoint: Uri.parse(_endpoint.text.trim()),
        enabled: _enabled,
      );
      // po poprawnym zapisie zamykamy okno
      await widget.service.configure(settings);
      if (mounted) Navigator.pop(context);
    } on ArgumentError {
      // przy niedozwolonym adresie pokazujemy wymagania serwera
      if (mounted) {
        setState(
          () => _error = 'Podaj pełny adres HTTPS usługi /reverse zgodnej z Photon, bez parametrów i loginu. Publiczny Nominatim nie jest obsługiwany.',
        );
      }
    } on FormatException {
      if (mounted) setState(() => _error = 'Niepoprawny adres serwera.');
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Nie udało się zapisać ustawień. Spróbuj ponownie.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // zwalnia pole adresu serwera po zamknięciu okna
  @override
  void dispose() {
    _endpoint.dispose();
    super.dispose();
  }

  // pokazuje przełącznik pobierania adresów i pole adresu serwera
  @override
  Widget build(BuildContext context) => PopScope(
    // w trakcie zapisu blokujemy zamknięcie okna
    canPop: !_saving,
    child: AlertDialog(
      scrollable: true,
      title: const Text('Ustawienia adresu'),
      // podczas odczytu pokazujemy ładowanie zamiast pól
      content: _loading
          ? const CircularProgressIndicator()
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Pobieranie adresów online'),
                  value: _enabled,
                  onChanged: _saving
                      ? null
                      : (value) => setState(() => _enabled = value),
                ),
                const Text(
                  'Współrzędne są wysyłane tylko po naciśnięciu „Pobierz adres”. Adres jest przybliżony. Zapis tankowania działa również bez internetu.',
                ),
                const SizedBox(height: 16),
                TextField(
                  key: const ValueKey('geocoding-endpoint'),
                  controller: _endpoint,
                  enabled: !_saving,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: 'Serwer Photon (HTTPS)',
                    helperText: 'Pełny adres /reverse, format JSON Photon',
                    helperMaxLines: 3,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Domyślnie: demonstracyjny Photon od komoot. Tylko niewielki ruch, bez gwarancji dostępności. Inny serwer musi obsługiwać Photon i dane OSM; sprawdź jego warunki przed zmianą.',
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
              ],
            ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Anuluj'),
        ),
        FilledButton(
          // przycisku zapisu można użyć gdy nie trwa żadna operacja
          onPressed: _loading || _saving ? null : _save,
          child: Text(_saving ? 'Zapisywanie…' : 'Zapisz ustawienia'),
        ),
      ],
    ),
  );
}
