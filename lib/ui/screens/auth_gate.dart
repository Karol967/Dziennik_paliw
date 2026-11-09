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
  void initState() {
    super.initState();
    unawaited(_start());
  }

  Future<void> _start() async {
    final watch = ++_watch;
    _stopWatching();
    _select(null, waiting: true);
    try {
      final auth = await widget.initialize().timeout(_startupTimeout);
      if (!mounted || watch != _watch) return;
      _auth = auth;
      _firstEvent = Timer(
        _startupTimeout,
        () => _sessionFailed(watch, 'Przekroczono czas sprawdzania sesji.'),
      );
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

  void _stopWatching() {
    _firstEvent?.cancel();
    unawaited(_subscription?.cancel());
    _subscription = null;
  }

  void _sessionFailed(int watch, String message) {
    if (!mounted || watch != _watch) return;
    _watch++;
    _stopWatching();
    _select(null, error: message);
  }

  void _select(AuthAccount? account, {bool waiting = false, String? error}) {
    if (account != null &&
        _account?.uid == account.uid &&
        _account?.projectId == account.projectId) {
      setState(() => _account = account);
      return;
    }
    if (account == null &&
        _account == null &&
        _error == error &&
        _waiting == waiting) {
      return;
    }
    _detachJournal();
    final navigation = ++_navigation;
    setState(() {
      _account = account;
      _waiting = waiting || account != null;
      _error = error;
    });
    if (account != null) unawaited(_openJournal(account, navigation));
  }

  void _detachJournal() {
    final controller = _controller;
    final database = _database;
    if (controller == null || database == null) return;
    _controller = null;
    _database = null;
    final pending = controller.waitForPendingOperations();
    controller.dispose();
    _closing = _closeJournal(database, pending);
  }

  Future<bool> _closeJournal(AppDatabase database, Future<void> pending) async {
    try {
      try {
        await pending;
      } finally {
        await database.close();
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _openJournal(AuthAccount account, int navigation) async {
    final closed = await _closing;
    if (!mounted || navigation != _navigation) return;
    if (!closed) {
      setState(() {
        _waiting = false;
        _error = 'Nie udało się zamknąć poprzedniego dziennika. Uruchom aplikację ponownie.';
      });
      return;
    }
    try {
      final database =
          widget.openDatabase?.call(account) ??
          AppDatabase(name: accountDatabaseName(account));
      setState(() {
        _database = database;
        _controller = RefuelingController(RefuelingRepository(database));
        _waiting = false;
      });
    } catch (_) {
      setState(() {
        _waiting = false;
        _error = 'Nie udało się otworzyć dziennika konta.';
      });
    }
  }

  @override
  void dispose() {
    _watch++;
    _stopWatching();
    _detachJournal();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final account = _account;
    final auth = _auth;
    final error = _error;
    final Widget home;
    if (_waiting) {
      home = const Scaffold(
        body: Center(
          child: CircularProgressIndicator(semanticsLabel: 'Sprawdzanie sesji'),
        ),
      );
    } else if (error != null) {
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
      home = HomeShell(
        controller: _controller,
        accountPage: (_) =>
            AccountScreen(email: account.email, onSignOut: auth!.signOut),
      );
    } else {
      home = AuthScreen(auth: auth!);
    }
    // Nowa sesja dostaje cały nowy Navigator, także dla otwartych dialogów.
    return FuelTrackApp(key: ValueKey(_navigation), home: home);
  }
}
