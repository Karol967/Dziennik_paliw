// tutaj zapisujemy ustawienia pobierania adresów w pliku na telefonie

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

import '../services/geocoding_settings.dart';

// ta wersja pamięta ustawienia adresów także po zamknięciu aplikacji
class FileGeocodingSettingsStore implements GeocodingSettingsStore {
  FileGeocodingSettingsStore({Future<File> Function()? file})
    : _file =
          file ??
          (() async => File(
            // plik ustawień leży w tym samym folderze co pliki baz
            path.join(await getDatabasesPath(), 'fueltrack_geocoding.json'),
          ));
  // wszystkie formularze mogą korzystać z jednego pliku ustawień
  static final shared = FileGeocodingSettingsStore();
  final Future<File> Function() _file;

  // odczytuje ustawienia z pliku albo zwraca domyślne gdy pliku jeszcze nie ma
  @override
  Future<GeocodingSettings> read() async {
    final file = await _file();
    // brak pliku przy pierwszym uruchomieniu oznacza ustawienia domyślne
    if (!await file.exists()) return GeocodingSettings();
    final data = jsonDecode(await file.readAsString());
    // sprawdzamy wersję i typ danych zanim użyjemy ustawień
    if (data is! Map<String, dynamic> ||
        data['version'] != 1 ||
        data['endpoint'] is! String ||
        data['enabled'] is! bool) {
      throw const FormatException('Niepoprawne ustawienia usługi adresowej.');
    }
    // po odczycie adres serwera przechodzi zwykłe sprawdzenie ustawień
    return GeocodingSettings(
      endpoint: Uri.parse(data['endpoint'] as String),
      enabled: data['enabled'] as bool,
    );
  }

  // zapisuje nowe ustawienia pobierania adresów
  @override
  Future<void> write(GeocodingSettings settings) async {
    final file = await _file();
    // najpierw zapisujemy plik tymczasowy żeby przerwany zapis nie uszkodził ustawień
    await file.parent.create(recursive: true);
    // zapis trafia najpierw do osobnego pliku obok właściwego
    final temporary = File('${file.path}.tmp');
    await temporary.writeAsString(
      jsonEncode({
        'version': 1,
        'endpoint': settings.endpoint.toString(),
        'enabled': settings.enabled,
      }),
      // czekamy aż treść zostanie zapisana w pliku
      flush: true,
    );
    // podmieniamy właściwy plik dopiero po zapisaniu całości
    await temporary.rename(file.path);
  }
}
