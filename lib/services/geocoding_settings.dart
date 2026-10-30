class GeocodingSettings {
  GeocodingSettings({Uri? endpoint, this.enabled = true})
    : endpoint = endpoint ?? Uri.parse('https://photon.komoot.io/reverse') {
    final uri = this.endpoint;
    if (uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        uri.path.isEmpty ||
        uri.host.toLowerCase().replaceFirst(RegExp(r'\.$'), '') ==
            'nominatim.openstreetmap.org') {
      throw ArgumentError(
        'Wymagany adres HTTPS serwera zgodnego z Photon, bez loginu, parametrów i fragmentu.',
      );
    }
  }
  final Uri endpoint;
  final bool enabled;
}

abstract interface class GeocodingSettingsStore {
  Future<GeocodingSettings> read();
  Future<void> write(GeocodingSettings settings);
}

class MemoryGeocodingSettingsStore implements GeocodingSettingsStore {
  MemoryGeocodingSettingsStore([GeocodingSettings? settings])
    : _settings = settings ?? GeocodingSettings();
  GeocodingSettings _settings;
  @override
  Future<GeocodingSettings> read() async => _settings;
  @override
  Future<void> write(GeocodingSettings settings) async {
    _settings = settings;
  }
}
