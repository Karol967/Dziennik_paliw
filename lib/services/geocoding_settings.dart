// tutaj ustawiamy z jakiego serwera można pobrać przybliżony adres i czy ta opcja jest włączona

class GeocodingSettings {
  // ustawia domyślny serwer albo sprawdza adres podany przez użytkownika
  GeocodingSettings({Uri? endpoint, this.enabled = true})
    // gdy nie ma własnego serwera używamy photona
    : endpoint = endpoint ?? Uri.parse('https://photon.komoot.io/reverse') {
    final uri = this.endpoint;
    // ustawienia wymagają adresu https i ścieżki wyszukiwania
    if (uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        uri.path.isEmpty ||
        // publiczny nominatim jest odrzucany bo aplikacja wysyła zapytania w formacie photona
        uri.host.toLowerCase().replaceFirst(RegExp(r'\.$'), '') ==
            'nominatim.openstreetmap.org') {
      throw ArgumentError(
        'Wymagany adres HTTPS serwera zgodnego z Photon, bez loginu, parametrów i fragmentu.',
      );
    }
  }
  final Uri endpoint;
  // ta flaga pozwala wyłączyć pobieranie adresów przez sieć
  final bool enabled;
}

// można podmienić sposób przechowywania ustawień bez zmiany usługi
abstract interface class GeocodingSettingsStore {
  Future<GeocodingSettings> read();
  Future<void> write(GeocodingSettings settings);
}

// ta wersja przechowuje ustawienia tylko podczas działania aplikacji
class MemoryGeocodingSettingsStore implements GeocodingSettingsStore {
  MemoryGeocodingSettingsStore([GeocodingSettings? settings])
    : _settings = settings ?? GeocodingSettings();
  GeocodingSettings _settings;
  // zwraca ustawienia trzymane w pamięci
  @override
  Future<GeocodingSettings> read() async => _settings;
  // podmienia ustawienia trzymane w pamięci
  @override
  Future<void> write(GeocodingSettings settings) async {
    _settings = settings;
  }
}
