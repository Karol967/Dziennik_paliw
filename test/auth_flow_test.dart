import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fueltrack/data/account_database.dart';
import 'package:fueltrack/data/app_database.dart';
import 'package:fueltrack/data/refueling_repository.dart';
import 'package:fueltrack/services/auth_service.dart';
import 'package:fueltrack/ui/screens/auth_gate.dart';
import 'package:fueltrack/ui/screens/refueling_details_screen.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fixtures/refueling_records.dart';

const alice = (projectId: 'test-project', uid: 'a', email: 'a@example.test');
const bob = (projectId: 'test-project', uid: 'b', email: 'b@example.test');

class FakeAuth implements AuthService {
  FakeAuth({this.account, this.emitInitial = true});

  AuthAccount? account;
  bool emitInitial;
  final _events = StreamController<AuthAccount?>.broadcast();
  final accounts = <String, AuthAccount>{};
  int requests = 0;
  String? resetEmail;
  bool offline = false;

  @override
  Stream<AuthAccount?> get session => Stream.multi((sink) {
    final subscription = _events.stream.listen(
      sink.add,
      onError: sink.addError,
    );
    sink.onCancel = subscription.cancel;
    if (emitInitial) sink.add(account);
  });

  void publish(AuthAccount? next) {
    account = next;
    _events.add(next);
  }

  void failSession() => _events.addError(StateError('test stream error'));

  void _request() {
    requests++;
    if (offline) throw AuthFailure.offline;
  }

  @override
  Future<void> signIn(String email, String password) async {
    _request();
    final account = accounts[email];
    if (account == null || password != 'HasloTest123') {
      throw AuthFailure.invalidCredentials;
    }
    publish(account);
  }

  @override
  Future<void> register(String email, String password) async {
    _request();
    if (accounts.containsKey(email)) throw AuthFailure.existingAccount;
    publish(
      accounts[email] = (projectId: 'test-project', uid: email, email: email),
    );
  }

  @override
  Future<void> resetPassword(String email) async {
    _request();
    resetEmail = email;
  }

  @override
  Future<void> signOut() async => publish(null);

  Future<void> close() => _events.close();
}

Future<void> press(WidgetTester tester, Finder button) async {
  await tester.ensureVisible(button);
  await tester.pump();
  await tester.tap(button);
  await tester.pump();
}

Finder filled(String text) => find.widgetWithText(FilledButton, text);

Future<void> fill(WidgetTester tester, String key, String value) async {
  final field = find.byKey(ValueKey('auth-$key'));
  await tester.ensureVisible(field);
  await tester.enterText(field, value);
  await tester.pump();
}

Future<void> waitFor(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 100; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 20));
    if (finder.evaluate().isNotEmpty) return;
  }
  expect(finder, findsOneWidget);
}

void main() {
  setUpAll(sqfliteFfiInit);

  test(
    'Nazwa bazy zależy od UID i projektu, a nie od e-maila lub ścieżki w UID',
    () {
      final original = accountDatabaseName(alice);
      expect(original, matches(r'^fueltrack_account_[0-9a-f]{64}\.db$'));
      expect(
        accountDatabaseName((
          projectId: alice.projectId,
          uid: alice.uid,
          email: 'nowy@example.test',
        )),
        original,
      );
      expect(accountDatabaseName(bob), isNot(original));
      expect(
        accountDatabaseName((
          projectId: 'inny-projekt',
          uid: alice.uid,
          email: alice.email,
        )),
        isNot(original),
      );
      expect(
        accountDatabaseName((
          projectId: 'x',
          uid: '../fueltrack.db',
          email: null,
        )),
        matches(r'^fueltrack_account_[0-9a-f]{64}\.db$'),
      );
      expect(original, isNot(AppDatabase.fileName));
    },
  );

  AuthGate app(FakeAuth auth, {AppDatabase Function(AuthAccount)? factory}) =>
      AuthGate(
        initialize: () async => auth,
        openDatabase:
            factory ??
            (_) => AppDatabase(
              factory: databaseFactoryFfi,
              databasePath: inMemoryDatabasePath,
            ),
      );

  Future<void> mount(WidgetTester tester, FakeAuth auth) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await auth.close();
    });
    await tester.pumpWidget(app(auth));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Puste pola, błędny e-mail i pokazanie hasła bez wywołania serwisu',
    (tester) async {
      final auth = FakeAuth();
      await mount(tester, auth);
      await press(tester, filled('Zaloguj się'));
      expect(find.text('Wpisz adres e-mail.'), findsOneWidget);
      expect(find.text('Wpisz hasło.'), findsOneWidget);
      await fill(tester, 'email', 'adres');
      await fill(tester, 'password', 'haslo');
      await press(tester, filled('Zaloguj się'));
      expect(find.text(AuthFailure.invalidEmail.message), findsOneWidget);
      await press(tester, find.byTooltip('Pokaż hasło'));
      expect(
        tester.widget<EditableText>(find.byType(EditableText).last).obscureText,
        isFalse,
      );
      expect(auth.requests, 0);
    },
  );

  testWidgets('Walidacja rejestracji, duplikat konta i udana rejestracja', (
    tester,
  ) async {
    final auth = FakeAuth()..accounts[alice.email] = alice;
    await mount(tester, auth);
    await press(tester, find.text('Utwórz konto'));
    await fill(tester, 'email', alice.email);
    await fill(tester, 'password', '123');
    await press(tester, filled('Zarejestruj się'));
    expect(find.text('Hasło musi mieć co najmniej 6 znaków.'), findsOneWidget);
    expect(find.text('Powtórz hasło.'), findsOneWidget);
    await fill(tester, 'password', 'HasloTest123');
    await fill(tester, 'confirm', 'inne');
    await press(tester, filled('Zarejestruj się'));
    expect(find.text('Hasła nie są takie same.'), findsOneWidget);
    expect(auth.requests, 0);
    await fill(tester, 'confirm', 'HasloTest123');
    await press(tester, filled('Zarejestruj się'));
    expect(find.text(AuthFailure.existingAccount.message), findsOneWidget);
    await fill(tester, 'email', 'nowe@example.test');
    await press(tester, filled('Zarejestruj się'));
    await waitFor(tester, find.byTooltip('Moje konto'));
    expect(auth.account?.email, 'nowe@example.test');
  });

  testWidgets(
    'Błędne hasło, brak internetu, poprawne logowanie i wylogowanie',
    (tester) async {
      final auth = FakeAuth()..accounts[alice.email] = alice;
      await mount(tester, auth);
      await fill(tester, 'email', ' ${alice.email} ');
      await fill(tester, 'password', 'zlehaslo');
      await press(tester, filled('Zaloguj się'));
      expect(find.text(AuthFailure.invalidCredentials.message), findsOneWidget);
      auth.offline = true;
      await fill(tester, 'password', 'HasloTest123');
      await press(tester, filled('Zaloguj się'));
      expect(find.text(AuthFailure.offline.message), findsOneWidget);
      auth.offline = false;
      await press(tester, filled('Zaloguj się'));
      await waitFor(tester, find.byTooltip('Moje konto'));
      await press(tester, find.byTooltip('Moje konto'));
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text(alice.email), findsOneWidget);
      await press(tester, filled('Wyloguj się'));
      await tester.pump();
      expect(filled('Zaloguj się'), findsOneWidget);
      expect(find.text(alice.email), findsNothing);
    },
  );

  testWidgets('Reset hasła wysyła adres i pokazuje neutralne potwierdzenie', (
    tester,
  ) async {
    final auth = FakeAuth();
    await mount(tester, auth);
    await press(tester, find.text('Nie pamiętasz hasła?'));
    await fill(tester, 'email', alice.email);
    await press(tester, filled('Wyślij link'));
    expect(auth.resetEmail, alice.email);
    expect(find.textContaining('Jeśli konto istnieje'), findsOneWidget);
    await press(tester, find.text('Wróć do logowania'));
    expect(filled('Zaloguj się'), findsOneWidget);
  });

  testWidgets(
    'Timeout pierwszej sesji nie otwiera bazy i pozwala ponowić sprawdzenie',
    (tester) async {
      final auth = FakeAuth(emitInitial: false);
      addTearDown(auth.close);
      await tester.pumpWidget(
        app(auth, factory: (_) => throw StateError('Brak sesji')),
      );
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.pump(const Duration(seconds: 16));
      expect(find.text('Przekroczono czas sprawdzania sesji.'), findsOneWidget);
      auth.emitInitial = true;
      await press(tester, filled('Spróbuj ponownie'));
      await tester.pumpAndSettle();
      expect(filled('Zaloguj się'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Zmiana sesji zamyka otwarte szczegóły i izoluje zapisane dane po ponownym otwarciu',
    (tester) async {
      final directory = Directory.systemTemp.createTempSync(
        'fueltrack_auth_test_',
      );
      final auth = FakeAuth(account: alice)..offline = true;
      final databases = <AppDatabase>[];
      AppDatabase open(AuthAccount account) {
        final database = AppDatabase(
          factory: databaseFactoryFfi,
          databasePath: path.join(directory.path, accountDatabaseName(account)),
        );
        databases.add(database);
        return database;
      }

      final initial = open(alice);
      await tester.runAsync(() async {
        await RefuelingRepository(initial)
            .create(refuelingRecord(stationName: 'Stacja tylko konta A'));
        await initial.close();
      });
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await auth.close();
        await tester.runAsync(() async {
          for (final database in databases) {
            await database.close();
            await databaseFactoryFfi.deleteDatabase(database.databasePath!);
          }
          await directory.delete();
        });
      });
      await tester.pumpWidget(app(auth, factory: open));
      await waitFor(tester, find.text('Stacja tylko konta A'));
      final connectionA = await tester.runAsync(() => databases.last.database);
      expect(connectionA?.isOpen, isTrue);
      expect(auth.requests, 0);
      await press(tester, find.text('Historia'));
      await waitFor(tester, find.text('Stacja tylko konta A'));
      await press(tester, find.text('Stacja tylko konta A').first);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(RefuelingDetailsScreen), findsOneWidget);

      auth.publish(bob);
      await tester.pump();
      await waitFor(tester, find.text('Dodaj tankowanie'));
      expect(connectionA?.isOpen, isFalse);
      expect(
        find.byType(RefuelingDetailsScreen, skipOffstage: false),
        findsNothing,
      );
      expect(
        find.text('Stacja tylko konta A', skipOffstage: false),
        findsNothing,
      );
      await press(tester, find.text('Historia'));
      await waitFor(tester, find.text('Jeszcze bez wpisów'));

      auth.publish(null);
      await tester.pumpAndSettle();
      expect(filled('Zaloguj się'), findsOneWidget);
      auth.publish(alice);
      await tester.pump();
      await waitFor(tester, find.text('Stacja tylko konta A'));
      auth.failSession();
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Nie udało się przywrócić sesji'),
        findsOneWidget,
      );
      expect(
        find.text('Stacja tylko konta A', skipOffstage: false),
        findsNothing,
      );
    },
  );
}
