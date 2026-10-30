import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

import '../services/geocoding_settings.dart';

class FileGeocodingSettingsStore implements GeocodingSettingsStore {
  FileGeocodingSettingsStore({Future<File> Function()? file})
    : _file =
          file ??
          (() async => File(
            path.join(await getDatabasesPath(), 'fueltrack_geocoding.json'),
          ));
  static final shared = FileGeocodingSettingsStore();
  final Future<File> Function() _file;

  @override
  Future<GeocodingSettings> read() async {
    final file = await _file();
    if (!await file.exists()) return GeocodingSettings();
    final data = jsonDecode(await file.readAsString());
    if (data is! Map<String, dynamic> ||
        data['version'] != 1 ||
        data['endpoint'] is! String ||
        data['enabled'] is! bool) {
      throw const FormatException('Niepoprawne ustawienia usługi adresowej.');
    }
    return GeocodingSettings(
      endpoint: Uri.parse(data['endpoint'] as String),
      enabled: data['enabled'] as bool,
    );
  }

  @override
  Future<void> write(GeocodingSettings settings) async {
    final file = await _file();
    // Plik tymczasowy i rename nie pozostawiają częściowego JSON po przerwaniu zapisu.
    await file.parent.create(recursive: true);
    final temporary = File('${file.path}.tmp');
    await temporary.writeAsString(
      jsonEncode({
        'version': 1,
        'endpoint': settings.endpoint.toString(),
        'enabled': settings.enabled,
      }),
      flush: true,
    );
    await temporary.rename(file.path);
  }
}
