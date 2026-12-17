// tutaj można pobrać pozycję i wpisać lub pobrać adres tankowania

import 'package:flutter/material.dart';

import '../../services/location_service.dart';
import '../controllers/location_controller.dart';
import 'refueling_form_section.dart';
import 'geocoding_attribution.dart';
import 'geocoding_settings_dialog.dart';

class RefuelingLocationSection extends StatefulWidget {
  const RefuelingLocationSection({required this.controller, super.key});
  // kontroler przechowuje aktualną pozycję i adres
  final LocationController controller;
  @override
  State<RefuelingLocationSection> createState() =>
      _RefuelingLocationSectionState();
}

class _RefuelingLocationSectionState extends State<RefuelingLocationSection> {
  LocationController get controller => widget.controller;
  late final TextEditingController _address;
  // ustawia początkową wartość pola adresu
  @override
  void initState() {
    super.initState();
    _address = TextEditingController(text: controller.address);
  }

  // uzupełnia pole gdy adres zmieni się poza ręczną edycją
  @override
  void didUpdateWidget(covariant RefuelingLocationSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    // po odpowiedzi z serwera pole dostaje adres z kontrolera
    final value = controller.address ?? '';
    if (_address.text != value) {
      _address.value = TextEditingValue(
        text: value,
        // po podmianie adresu ustawiamy kursor na końcu tekstu
        selection: TextSelection.collapsed(offset: value.length),
      );
    }
  }

  // zwalnia pole adresu po zamknięciu formularza
  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  // zamienia współrzędne na czytelny tekst
  String coordinates(LocationFix fix) =>
      '${fix.latitude.toStringAsFixed(6).replaceAll('.', ',')}, ${fix.longitude.toStringAsFixed(6).replaceAll('.', ',')}';
  // zamienia dokładność pomiaru na tekst do wyświetlenia
  String accuracy(LocationFix fix) => fix.accuracyMeters == null
      ? 'Dokładność: brak informacji'
      : 'Szacowana dokładność: ± ${fix.accuracyMeters!.ceil()} m';

  // pokazuje pozycję i adres oraz przyciski do ich zmiany
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final fix = controller.fix;
    final pending = controller.pendingFix;
    return RefuelingFormSection(
      title: 'Lokalizacja stacji',
      icon: Icons.location_on_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            fix == null && controller.address == null
                ? 'Nie dodano lokalizacji'
                : fix?.measuredAt != null
                ? 'Wybrana lokalizacja'
                : 'Zapisana lokalizacja',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          // pokażemy współrzędne tylko jeśli przyjęto już pozycję
          if (fix != null) ...[
            Text(
              'Szerokość geograficzna: ${fix.latitude.toStringAsFixed(6).replaceAll('.', ',')}',
            ),
            Text(
              'Długość geograficzna: ${fix.longitude.toStringAsFixed(6).replaceAll('.', ',')}',
            ),
            Text(accuracy(fix)),
            if (fix.approximate)
              const Text(
                'Lokalizacja przybliżona — może wskazywać okolicę zamiast stacji.',
              ),
          ],
          const SizedBox(height: 8),
          const Text(
            'Lokalizacja jest opcjonalna. Pobieramy ją tylko na Twoje żądanie.',
          ),
          if (controller.message != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  controller.message!,
                  style: TextStyle(
                    color: controller.failure == null
                        ? colors.onSurfaceVariant
                        : colors.error,
                  ),
                ),
              ),
            ),
          // przybliżony pomiar wyświetlamy osobno przed zatwierdzeniem
          if (pending != null) ...[
            const SizedBox(height: 8),
            Text(
              fix == null && controller.address == null
                  ? 'Zatwierdź pomiar, aby zapisać współrzędne.'
                  : 'Zapis bez potwierdzenia zachowa dotychczasową lokalizację.',
            ),
            const SizedBox(height: 8),
            Text('Nowy pomiar: ${coordinates(pending)}'),
            Text(accuracy(pending)),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                TextButton(
                  // ten przycisk przyjmuje pomiar czekający na decyzję
                  onPressed: controller.acceptPending,
                  child: const Text('Użyj tego pomiaru'),
                ),
                TextButton(
                  onPressed: controller.discardPending,
                  child: const Text('Odrzuć pomiar'),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          OutlinedButton.icon(
            key: const ValueKey('fetch-location'),
            // pobieranie pozycji wymaga kliknięcia użytkownika
            onPressed: controller.loading ? null : controller.fetch,
            icon: controller.loading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.my_location_rounded),
            label: Text(
              controller.loading
                  ? 'Pobieranie lokalizacji…'
                  : 'Pobierz lokalizację',
              textAlign: TextAlign.center,
            ),
          ),
          if (controller.loading)
            TextButton(
              onPressed: controller.cancel,
              child: const Text('Anuluj pobieranie'),
            ),
          if (fix != null || controller.address != null)
            TextButton.icon(
              // przy usuwaniu pozycji czyścimy też przypisany adres
              onPressed: controller.loading ? null : controller.remove,
              icon: const Icon(Icons.location_off_outlined),
              label: const Text('Usuń lokalizację'),
            ),
          if (controller.failure == LocationFailureKind.disabled)
            TextButton(
              // przy wyłączonej lokalizacji odsyłamy do ustawień telefonu
              onPressed: () => controller.openSettings(location: true),
              child: const Text('Ustawienia lokalizacji'),
            ),
          if (controller.failure == LocationFailureKind.deniedForever ||
              pending?.approximate == true)
            TextButton(
              // przy blokadzie zgody otwieramy ustawienia aplikacji
              onPressed: () => controller.openSettings(location: false),
              child: const Text('Ustawienia aplikacji'),
            ),
          const SizedBox(height: 20),
          TextField(
            key: const ValueKey('location-address'),
            controller: _address,
            maxLength: 500,
            minLines: 1,
            maxLines: 4,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Adres (opcjonalnie)',
              helperText: 'Wpisz ręcznie lub pobierz przybliżony adres dla wybranych współrzędnych.',
              helperMaxLines: 3,
            ),
            // ręczna zmiana adresu przechodzi od razu do kontrolera
            onChanged: controller.setAddress,
            onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
          ),
          const SizedBox(height: 12),
          // adres w sieci wyszukujemy osobnym przyciskiem
          OutlinedButton.icon(
            key: const ValueKey('fetch-address'),
            onPressed:
                fix == null || controller.loading || controller.addressLoading
                ? null
                : controller.fetchAddress,
            icon: controller.addressLoading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.travel_explore_outlined),
            label: Text(
              controller.addressLoading
                  ? 'Pobieranie adresu…'
                  : 'Pobierz adres',
              textAlign: TextAlign.center,
            ),
          ),
          if (controller.addressLoading)
            TextButton(
              // można przerwać pobieranie adresu
              onPressed: controller.cancelAddress,
              child: const Text('Anuluj pobieranie adresu'),
            ),
          if (controller.address != null)
            TextButton(
              // usunięcie samego adresu pozwala zachować współrzędne
              onPressed: controller.removeAddress,
              child: const Text('Usuń adres'),
            ),
          if (controller.addressMessage != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  controller.addressMessage!,
                  style: TextStyle(
                    color: controller.addressFailure == null
                        ? colors.onSurfaceVariant
                        : colors.error,
                  ),
                ),
              ),
            ),
          const SizedBox(height: 8),
          const Text(
            '„Pobierz adres” wysyła współrzędne do wybranego serwera Photon. Wynik może wskazywać pobliski obiekt, nie konkretną stację. Możesz zapisać same współrzędne lub wpisać adres bez GPS.',
          ),
          TextButton(
            // okno ustawień dostaje tę samą usługę która wyszukuje adresy
            onPressed: controller.loading
                ? null
                : () async {
                    await controller.cancelAddress();
                    if (!context.mounted) return;
                    await showDialog<void>(
                      context: context,
                      builder: (_) => GeocodingSettingsDialog(
                        service: controller.geocodingService,
                      ),
                    );
                  },
            child: const Text('Ustawienia adresu'),
          ),
          const GeocodingAttribution(),
        ],
      ),
    );
  }
}
