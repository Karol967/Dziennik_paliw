// tutaj sprawdzamy stan logowania i wybieramy ekran startowy
// po zalogowaniu podłączamy też osobny dziennik dla wybranego konta

import 'dart:async';

import 'package:flutter/material.dart';

import '../../app.dart';
import '../../data/account_database.dart';
import '../../data/app_database.dart';
import '../../data/refueling_repository.dart';
import '../../services/auth_service.dart';
import '../controllers/refueling_controller.dart';
import 'account_screen.dart';
import 'auth_screen.dart';
import 'home_shell.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({required this.initialize, this.openDatabase, super.key});

  final Future<AuthService> Function() initialize;
  final AppDatabase Function(AuthAccount)? openDatabase;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  static const _startupTimeout = Duration(seconds: 15);
  AuthService? _auth;
  StreamSubscription<AuthAccount?>? _subscription;
  Timer? _firstEvent;
  AuthAccount? _account;
  AppDatabase? _database;
  RefuelingController? _controller;
  Future<bool> _closing = Future.value(true);
  int _watch = 0;
  int _navigation = 0;
  bool _waiting = true;
  String? _error;

  @override
  void initState() { // funkcja uruchamiana podczas tworzenia widgetu, rozpoczyna proces inicjalizacji i sprawdzania sesji
    super.initState(); //wykonuje metode nadrzędnej klasy
    unawaited(_start()); //inicjalizuje usługę logowania a następnie zaczyna nasłuchiwać zmian sesji użytkownika
  }

 // rozpoczyna sprawdzanie sesji, inicjalizuje usługę logowania, sprawdza aktualną sesję użytkownika,
  Future<void> _start() async {
    final watch = ++_watch;
    _stopWatching();
    _select(null, waiting: true);
    try {
       // Inicjalizujemy Firebase z limitem czasu 15 sekund.
      final auth = await widget.initialize().timeout(_startupTimeout);
      if (!mounted || watch != _watch) return;
      _auth = auth;
      _firstEvent = Timer(
        _startupTimeout,
        () => _sessionFailed(watch, 'Przekroczono czas sprawdzania sesji.'),
      );
      //aplikacja odbiera informacje o sesji i decyduje które ekrany wyświetlić
      _subscription = auth.session.listen(
        (account) {
          if (!mounted || watch != _watch) return;
          _firstEvent?.cancel();
          _select(account);
        },
        onError: (Object error, StackTrace stack) => _sessionFailed(
          watch,
          'Nie udało się przywrócić sesji. Spróbuj ponownie.',
        ),
        onDone: () => _sessionFailed(watch, 'Utracono dostęp do sesji.'),
      );
    } on TimeoutException {
      _sessionFailed(watch, 'Przekroczono czas uruchamiania logowania.');
    } on AuthFailure catch (failure) {
      _sessionFailed(watch, failure.message);
    } catch (_) {
      _sessionFailed(watch, AuthFailure.unavailable.message);
    }
  }

  // kończy nasłuchiwanie zmian sesji
  void _stopWatching() {
    // licznik jest potrzebny tylko do chwili otrzymania pierwszej odpowiedzi
    _firstEvent?.cancel();
    // odłączamy się od usługi w tle i usuwamy odwołanie do nasłuchiwania
    unawaited(_subscription?.cancel());
    _subscription = null;
  }

  // kończy nieudaną próbę i przekazuje tekst błędu do widoku
  void _sessionFailed(int watch, String message) {
    // spóźniona odpowiedź ze starej próby nie zmienia obecnej sesji
    if (!mounted || watch != _watch) return;
    // zmieniamy numer żeby kolejne odpowiedzi z tej próby straciły ważność
    _watch++;
    _stopWatching();
    _select(null, error: message);
  }

  // reaguje na zmiane zalogowanego konta, aktualizuje konto i decyduje czy trzeba przełączyć dziennik
  void _select(AuthAccount? account, {bool waiting = false, String? error}) {
    // przy tym samym użytkowniku i projekcie aktualizujemy dane konta bez zmiany bazy
    if (account != null &&
        _account?.uid == account.uid &&
        _account?.projectId == account.projectId) {
      setState(() => _account = account);
      return;
    }
    // pomijamy odświeżenie jeśli stan bez konta jest już taki sam
    if (account == null &&
        _account == null &&
        _error == error &&
        _waiting == waiting) {
      return;
    }
    // odejście od poprzedniego konta zaczynamy od odłączenia jego dziennika
    _detachJournal();
    // ten numer pozwoli sprawdzić czy wynik otwarcia bazy jest nadal aktualny
    final navigation = ++_navigation;
    setState(() {
      _account = account;
      // po zalogowaniu wciąż pokazujemy ładowanie aż dziennik będzie gotowy
      _waiting = waiting || account != null;
      _error = error;
    });
    // przygotowuje dziennik uzytkownika, dziennik przygotowujemy w tle tylko dla zalogowanego konta
    if (account != null) unawaited(_openJournal(account, navigation));
  }

  // odłącza dziennik od ekranu i rozpoczyna zamykanie
  void _detachJournal() {
    final controller = _controller;
    final database = _database;
    if (controller == null || database == null) return;
    // od razu usuwamy bazę i kontroler ze stanu bieżącego widoku
    _controller = null;
    _database = null;
    // zapamiętujemy rozpoczęte operacje zanim wyłączymy kontroler
    final pending = controller.waitForPendingOperations();
    controller.dispose();
    // kolejny dziennik będzie mógł poczekać na zamknięcie tego pliku
    _closing = _closeJournal(database, pending);
  }

  // czeka na odczyt i zapis przed zamknięciem pliku bazy
  Future<bool> _closeJournal(AppDatabase database, Future<void> pending) async {
    try {
      try {
        await pending;
      } finally {
        // próbujemy zamknąć plik także gdy jedna z operacji zgłosiła błąd
        await database.close();
      }
      return true;
    } catch (_) {
      // nieudane zakończenie operacji lub zamknięcie bazy zatrzyma zmianę dziennika
      return false;
    }
  }

  // przygotowuje dziennik dla nowego konta po zakończeniu pracy starego
  Future<void> _openJournal(AuthAccount account, int navigation) async {
    final closed = await _closing;
    // w trakcie czekania użytkownik mógł zmienić konto albo zamknąć widok
    if (!mounted || navigation != _navigation) return;
    if (!closed) {
      // pokazujemy błąd zamiast uruchamiać następny dziennik
      setState(() {
        _waiting = false;
        _error = 'Nie udało się zamknąć poprzedniego dziennika. Uruchom aplikację ponownie.';
      });
      return;
    }
    try {
      // w testach można podać bazę a zwykle jej nazwa wynika z danych konta
      final database =
          widget.openDatabase?.call(account) ??
          AppDatabase(name: accountDatabaseName(account));
      setState(() {
        _database = database;
        // repozytorium i kontroler od tej chwili korzystają z bazy tego konta
        _controller = RefuelingController(RefuelingRepository(database));
        // główny widok może już się otworzyć i zacząć czytać tankowania
        _waiting = false;
      });
    } catch (_) {
      // przy błędzie przygotowania dziennika zastępujemy ładowanie komunikatem
      setState(() {
        _waiting = false;
        _error = 'Nie udało się otworzyć dziennika konta.';
      });
    }
  }

  // odłącza sesję i dziennik przy usuwaniu widoku
  @override
  void dispose() {
    // unieważniamy odpowiedzi z ostatniej próby logowania
    _watch++;
    _stopWatching();
    _detachJournal();
    super.dispose();
  }

  // wybiera jeden ekran dla bieżącego stanu sesji
  @override
  Widget build(BuildContext context) {
    final account = _account;
    final auth = _auth;
    final error = _error;
    final Widget home;
    // ładowanie trwa przy sprawdzaniu sesji albo przygotowaniu dziennika
    if (_waiting) {
      home = const Scaffold(
        body: Center(
          child: CircularProgressIndicator(semanticsLabel: 'Sprawdzanie sesji'),
        ),
      );
    } else if (error != null) {
      // po błędzie pokazujemy komunikat i pozwalamy zacząć próbę od nowa
      home = Scaffold(
        appBar: AppBar(title: const Text('FuelTrack')),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(error, textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  FilledButton(
                    // ponowienie uruchamia sprawdzanie od początku
                    onPressed: _start,
                    child: const Text('Spróbuj ponownie'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } else if (account != null && _controller != null) {
      // konto i jego kontroler są już gotowe więc przechodzimy do dziennika
      home = HomeShell(
        controller: _controller,
        // ekran konta dostaje adres email i funkcję wylogowania
        accountPage: (_) =>
            AccountScreen(email: account.email, onSignOut: auth!.signOut),
      );
    } else {
      // jeśli nikt nie jest zalogowany pokazujemy formularz logowania
      home = AuthScreen(auth: auth!);
    }
    // nowy klucz zaczyna nawigację od nowa i usuwa otwarte okna starej sesji
    return FuelTrackApp(key: ValueKey(_navigation), home: home);
  }
}

