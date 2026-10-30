import 'package:integration_test/integration_test_driver.dart';

Future<void> main() => integrationDriver(
  responseDataCallback: (data) async {
    final environment = data?['environment'] as Map?;
    final phase = environment?['phase'];
    if (!['before', 'after'].contains(phase)) {
      throw StateError('Niepoprawna faza raportu.');
    }
    await writeResponseData(
      data,
      destinationDirectory: '.dart_tool',
      testOutputFilename: 'stage6-$phase-profile',
    );
  },
  writeResponseOnFailure: true,
);
