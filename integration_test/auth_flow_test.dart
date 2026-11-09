import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fueltrack/data/account_database.dart';
import 'package:fueltrack/data/app_database.dart';
import 'package:fueltrack/services/auth_service.dart';
import 'package:fueltrack/services/firebase_auth_service.dart';
import 'package:fueltrack/ui/screens/auth_gate.dart';
import 'package:fueltrack/ui/screens/refueling_form_screen.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

import 'refueling_crud_test.dart' show enter;

const _project = 'demo-fueltrack-stage7';
const _password = 'FuelTrackTest123!';
const _stationA = 'Stacja konta A';
const _stationB = 'Stacja konta B';
const _offlineStation = 'Stacja zapisana offline';
const _editedOfflineStation = 'Stacja edytowana offline';

Future<void> tap(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(
    finder,
    findsOneWidget,
    reason:
        'Ekran: ${tester.widgetList<Text>(find.byType(Text)).map((text) => text.data).whereType<String>().take(12).join(' / ')}',
  );
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pump();
  final pending = find.textContaining(
    RegExp('^(Proszę czekać|Wylogowywanie|Zapisywanie)…\$'),
  );
  for (var i = 0; i < 150 && pending.evaluate().isNotEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(pending, findsNothing);
  await tester.pumpAndSettle(
    const Duration(milliseconds: 100),
    EnginePhase.sendSemanticsUpdate,
    const Duration(seconds: 40),
  );
}

Finder button(String text) => find.widgetWithText(FilledButton, text);

Future<void> credentials(
  WidgetTester tester,
  String email, {
  bool register = false,
  String password = _password,
}) async {
  if (register) await tap(tester, find.text('Utwórz konto'));
  await enter(tester, 'auth-email', email);
  await enter(tester, 'auth-password', password);
  if (register) await enter(tester, 'auth-confirm', password);
  await tap(tester, button(register ? 'Zarejestruj się' : 'Zaloguj się'));
}

Future<void> logOut(WidgetTester tester, String email) async {
  await tap(tester, find.byTooltip('Moje konto'));
  expect(find.text(email), findsOneWidget);
  await tap(tester, button('Wyloguj się'));
  expect(button('Zaloguj się'), findsOneWidget);
}

Future<void> addRefueling(
  WidgetTester tester,
  String station,
  String odometer,
) async {
  await tap(tester, button('Dodaj tankowanie'));
  await enter(tester, 'odometer', odometer);
  await enter(tester, 'liters', '25,500');
  await enter(tester, 'price-per-liter', '6,00');
  await enter(tester, 'station', station);
  await tap(tester, button('Zapisz tankowanie'));
  expect(find.byType(RefuelingFormScreen), findsNothing);
  expect(find.text(station), findsOneWidget);
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.testTextInput.register();
  const run = String.fromEnvironment('FUELTRACK_TEST_RUN');
  const phase = String.fromEnvironment('FUELTRACK_TEST_PHASE');
  testWidgets('Firebase Auth Emulator, SQLite i zimny start: $phase', (
    tester,
  ) async {
    if (appFlavor != 'integration' ||
        !RegExp(r'^[0-9]{10,20}$').hasMatch(run) ||
        !['create', 'offline', 'verify'].contains(phase)) {
      throw StateError(
        'Test wymaga wariantu integration, unikalnego numeru i poprawnej fazy.',
      );
    }
    final app = await Firebase.initializeApp(
      name: 'stage7-$run',
      demoProjectId: _project,
    );
    expect(app.options.projectId, _project);
    final auth = FirebaseAuth.instanceFor(app: app);
    await auth.useAuthEmulator('10.0.2.2', 19099);
    final databaseDirectory = await getDatabasesPath();
    final databases = <String, AppDatabase>{};
    final projects = <String>{};
    final alice = 'a-$run@example.test';
    final bob = 'b-$run@example.test';
    final prefix = 'fueltrack_test_7_${run}_';
    AppDatabase databaseFor(AuthAccount account) {
      projects.add(account.projectId);
      final databasePath = path.join(
        databaseDirectory,
        '$prefix${accountDatabaseName(account)}',
      );
      final database = AppDatabase(databasePath: databasePath);
      databases[databasePath] = database;
      return database;
    }

    try {
      await tester.pumpWidget(
        AuthGate(
          initialize: () async => FirebaseAuthService(auth),
          openDatabase: databaseFor,
        ),
      );
      await tester.pumpAndSettle();
      if (phase == 'create') {
        expect(auth.currentUser, isNull);
        await credentials(tester, alice, register: true);
        expect(auth.currentUser?.email, alice);
        await addRefueling(tester, _stationA, '1000');
        await logOut(tester, alice);
        await credentials(tester, bob, register: true);
        expect(auth.currentUser?.email, bob);
        expect(find.text(_stationA, skipOffstage: false), findsNothing);
        await addRefueling(tester, _stationB, '2000');
        await logOut(tester, bob);
        await credentials(tester, alice, password: 'Niepoprawne123!');
        expect(
          find.text(AuthFailure.invalidCredentials.message),
          findsOneWidget,
        );
        await tap(tester, find.text('Nie pamiętasz hasła?'));
        await enter(tester, 'auth-email', alice);
        await tap(tester, button('Wyślij link'));
        expect(find.textContaining('Jeśli konto istnieje'), findsOneWidget);
        await tap(tester, find.text('Wróć do logowania'));
        await credentials(tester, alice);
        expect(auth.currentUser?.email, alice);
        expect(find.text(_stationA), findsOneWidget);
        expect(find.text(_stationB, skipOffstage: false), findsNothing);
      } else if (phase == 'offline') {
        // Systemowy tryb samolotowy oraz wyłączone Wi-Fi i dane ustawia operator testu.
        expect(auth.currentUser?.email, alice);
        expect(find.text(_stationA), findsOneWidget);
        await addRefueling(tester, _offlineStation, '1100');
        await tap(tester, find.text('Historia'));
        expect(find.text(_stationA), findsOneWidget);
        await tap(tester, find.text(_offlineStation));
        await tap(tester, find.widgetWithText(OutlinedButton, 'Edytuj'));
        await enter(tester, 'station', _editedOfflineStation);
        await tap(tester, button('Zapisz zmiany'));
        expect(find.byType(RefuelingFormScreen), findsNothing);
        expect(find.text(_editedOfflineStation), findsWidgets);
        await tap(tester, find.byTooltip('Wstecz'));
        await tap(tester, find.text('Pulpit'));
        await addRefueling(tester, 'Wpis do usunięcia offline', '1200');
        await tap(tester, find.text('Wpis do usunięcia offline'));
        await tap(tester, find.widgetWithText(OutlinedButton, 'Usuń'));
        await tap(tester, button('Usuń'));
        expect(
          find.text('Wpis do usunięcia offline', skipOffstage: false),
          findsNothing,
        );
        expect(find.text(_stationB, skipOffstage: false), findsNothing);
        await tap(tester, find.text('Statystyki'));
        expect(find.textContaining('306,00'), findsWidgets);
      } else {
        expect(auth.currentUser?.email, alice);
        expect(find.text(_editedOfflineStation), findsOneWidget);
        await logOut(tester, alice);
        await credentials(tester, bob);
        expect(find.text(_stationB), findsOneWidget);
        expect(
          find.text(_editedOfflineStation, skipOffstage: false),
          findsNothing,
        );
        await logOut(tester, bob);
        await credentials(tester, alice);
        expect(find.text(_editedOfflineStation), findsOneWidget);
        await logOut(tester, alice);
      }
      expect(projects, {_project});
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      for (final database in databases.values) {
        await database.close();
      }
      if (phase == 'verify') {
        for (final databasePath in databases.keys) {
          if (path.basename(databasePath).startsWith(prefix)) {
            await deleteDatabase(databasePath);
          }
        }
        await app.delete();
      }
    }
  });
}
