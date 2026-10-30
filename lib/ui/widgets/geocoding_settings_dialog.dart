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
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final settings = await widget.service.settings();
      if (!mounted) return;
      _endpoint.text = settings.endpoint.toString();
      _enabled = settings.enabled;
    } catch (_) {
      if (!mounted) return;
      _error = 'Nie udało się odczytać ustawień. Możesz zapisać poprawną konfigurację ponownie.';
      _endpoint.text = GeocodingSettings().endpoint.toString();
      _enabled = false;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    if (_saving || _loading) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final settings = GeocodingSettings(
        endpoint: Uri.parse(_endpoint.text.trim()),
        enabled: _enabled,
      );
      await widget.service.configure(settings);
      if (mounted) Navigator.pop(context);
    } on ArgumentError {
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

  @override
  void dispose() {
    _endpoint.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      scrollable: true,
      title: const Text('Ustawienia adresu'),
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
          onPressed: _loading || _saving ? null : _save,
          child: Text(_saving ? 'Zapisywanie…' : 'Zapisz ustawienia'),
        ),
      ],
    ),
  );
}
