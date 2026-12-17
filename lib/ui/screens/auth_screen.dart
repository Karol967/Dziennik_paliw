// tutaj użytkownik może się zalogować założyć konto albo odzyskać hasło

import 'package:flutter/material.dart';

import '../../services/auth_service.dart';

// każdy tryb ma tytuł opis i napis na przycisku
enum _AuthForm {
  signIn('Zaloguj się', 'Zaloguj się', 'Otwórz swój dziennik tankowań.'),
  register(
    'Utwórz konto',
    'Zarejestruj się',
    'Utwórz konto dla swojego dziennika.',
  ),
  reset(
    'Resetowanie hasła',
    'Wyślij link',
    'Podaj adres e-mail swojego konta.',
  );

  const _AuthForm(this.title, this.action, this.description);
  final String title;
  final String action;
  final String description;
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({required this.auth, super.key});

  // widok korzysta z przekazanej usługi logowania
  final AuthService auth;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  // te obiekty przechowują wpisany adres i oba pola hasła
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  final _form = GlobalKey<FormState>();
  // na starcie pokazujemy formularz logowania
  _AuthForm _mode = _AuthForm.signIn;
  bool _showPassword = false;
  bool _showConfirmation = false;
  // w trakcie akcji blokujemy ponowne wysłanie formularza
  bool _busy = false;
  String? _error;
  String? _success;

  // przełącza rodzaj formularza i czyści pola hasła
  void _changeMode(_AuthForm mode) {
    FocusScope.of(context).unfocus();
    // przy przełączeniu adres zostaje a pola hasła są czyszczone
    _password.clear();
    _confirmation.clear();
    setState(() {
      _mode = mode;
      // w nowym trybie hasła są znowu ukryte
      _showPassword = false;
      _showConfirmation = false;
      _error = null;
      _success = null;
    });
  }

  // sprawdza pola i wykonuje wybraną akcję na koncie
  Future<void> _submit() async {
    // przed wysłaniem sprawdzamy wszystkie aktualnie pokazane pola
    if (_busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      // blokujemy przyciski i czyścimy komunikaty z poprzedniej próby
      _busy = true;
      _error = null;
      _success = null;
    });
    try {
      // usuwamy zbędne spacje z adresu przed przekazaniem do usługi
      final email = _email.text.trim();
      switch (_mode) {
        case _AuthForm.signIn:
          // po zalogowaniu ekran startowy sam otrzyma wiadomość o sesji
          await widget.auth.signIn(email, _password.text);
        case _AuthForm.register:
          // rejestracja zakłada konto i loguje nowego użytkownika
          await widget.auth.register(email, _password.text);
        case _AuthForm.reset:
          // zmiana hasła potrzebuje tylko adresu email
          await widget.auth.resetPassword(email);
          if (mounted) {
            // potwierdzenie wysłania nie zdradza czy konto istnieje
            setState(
              () => _success = 'Jeśli konto istnieje, otrzymasz wiadomość z linkiem do zmiany hasła. Sprawdź także folder spam.',
            );
          }
      }
    } catch (error) {
      // ekran mógł już zostać zamknięty w trakcie czekania
      if (!mounted) return;
      setState(() {
        // znany błąd ma swój komunikat a pozostałe mają ogólny tekst
        _error = error is AuthFailure
            ? error.message
            : AuthFailure.unavailable.message;
      });
    } finally {
      // odblokowujemy ekran gdy operacja się zakończy i ekran dalej istnieje
      if (mounted) setState(() => _busy = false);
    }
  }

  // sprawdza czy wpisano poprawny adres email
  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'Wpisz adres e-mail.';
    // sprawdzamy podstawowy układ adresu ze znakiem małpy
    return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)
        ? null
        : AuthFailure.invalidEmail.message;
  }

  // sprawdza czy wpisano hasło i czy jest dość długie przy rejestracji
  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) return 'Wpisz hasło.';
    // minimalną długość hasła sprawdzamy przy tworzeniu konta
    if (_mode == _AuthForm.register && value.runes.length < 6) {
      return 'Hasło musi mieć co najmniej 6 znaków.';
    }
    return null;
  }

  // sprawdza czy oba wpisane hasła są takie same
  String? _validateConfirmation(String? value) {
    if (value == null || value.isEmpty) return 'Powtórz hasło.';
    return value == _password.text ? null : 'Hasła nie są takie same.';
  }

  // tworzy pole hasła z opcją pokazania wpisanego tekstu
  Widget _passwordField({bool confirmation = false}) {
    // każde z dwóch pól ma własne ustawienie widoczności hasła
    final show = confirmation ? _showConfirmation : _showPassword;
    final hasNext = _mode == _AuthForm.register && !confirmation;
    return TextFormField(
      key: ValueKey(confirmation ? 'auth-confirm' : 'auth-password'),
      controller: confirmation ? _confirmation : _password,
      enabled: !_busy,
      obscureText: !show,
      autocorrect: false,
      enableSuggestions: false,
      keyboardType: TextInputType.visiblePassword,
      autofillHints: [
        _mode == _AuthForm.register
            ? AutofillHints.newPassword
            : AutofillHints.password,
      ],
      textInputAction: hasNext ? TextInputAction.next : TextInputAction.done,
      // ostatnie pole może wysłać formularz prosto z klawiatury
      onFieldSubmitted: hasNext ? null : (_) => _submit(),
      validator: confirmation ? _validateConfirmation : _validatePassword,
      decoration: InputDecoration(
        labelText: confirmation ? 'Powtórz hasło' : 'Hasło',
        prefixIcon: const Icon(Icons.lock_outline),
        suffixIcon: IconButton(
          tooltip: confirmation
              ? (show ? 'Ukryj powtórzone hasło' : 'Pokaż powtórzone hasło')
              : (show ? 'Ukryj hasło' : 'Pokaż hasło'),
          icon: Icon(
            show ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          ),
          onPressed: _busy
              ? null
              : () => setState(() {
                  if (confirmation) {
                    _showConfirmation = !show;
                  } else {
                    _showPassword = !show;
                  }
                }),
        ),
      ),
    );
  }

  // zwalnia pola emaila i haseł przy zamykaniu ekranu
  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  // pokazuje pola i przyciski pasujące do wybranego trybu
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isReset = _mode == _AuthForm.reset;
    return PopScope(
      canPop: _mode == _AuthForm.signIn && !_busy,
      onPopInvokedWithResult: (didPop, _) {
        // przycisk wstecz z rejestracji albo resetu wraca do logowania
        if (!didPop && !_busy && _mode != _AuthForm.signIn) {
          _changeMode(_AuthForm.signIn);
        }
      },
      child: Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: AutofillGroup(
                  onDisposeAction: AutofillContextAction.cancel,
                  child: Form(
                    key: _form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        CircleAvatar(
                          radius: 32,
                          backgroundColor: theme.colorScheme.primaryContainer,
                          foregroundColor: theme.colorScheme.onPrimaryContainer,
                          child: const Icon(
                            Icons.local_gas_station_rounded,
                            size: 30,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'FuelTrack',
                          style: theme.textTheme.headlineMedium,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 28),
                        Text(_mode.title, style: theme.textTheme.titleLarge),
                        const SizedBox(height: 8),
                        Text(
                          _mode.description,
                          style: theme.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 20),
                        KeyedSubtree(
                          // przy zmianie trybu flutter od nowa tworzy pola i stan ich sprawdzenia
                          key: ValueKey(_mode),
                          child: Column(
                            children: [
                              TextFormField(
                                key: const ValueKey('auth-email'),
                                controller: _email,
                                enabled: !_busy,
                                keyboardType: TextInputType.emailAddress,
                                autocorrect: false,
                                enableSuggestions: false,
                                autofillHints: const [AutofillHints.email],
                                textInputAction: isReset
                                    ? TextInputAction.done
                                    : TextInputAction.next,
                                onFieldSubmitted: isReset
                                    ? (_) => _submit()
                                    : null,
                                validator: _validateEmail,
                                decoration: const InputDecoration(
                                  labelText: 'Adres e-mail',
                                  prefixIcon: Icon(Icons.mail_outline),
                                ),
                              ),
                              // przy odzyskiwaniu hasła zostawiamy tylko pole adresu
                              if (!isReset) ...[
                                const SizedBox(height: 16),
                                _passwordField(),
                              ],
                              // drugie pole hasła pojawia się wyłącznie przy rejestracji
                              if (_mode == _AuthForm.register) ...[
                                const SizedBox(height: 16),
                                _passwordField(confirmation: true),
                              ],
                            ],
                          ),
                        ),
                        if (_error case final error?) ...[
                          const SizedBox(height: 16),
                          Semantics(
                            // czytnik ekranu może odczytać nowy komunikat błędu
                            liveRegion: true,
                            child: Text(
                              error,
                              style: TextStyle(color: theme.colorScheme.error),
                            ),
                          ),
                        ],
                        if (_success case final success?) ...[
                          const SizedBox(height: 16),
                          Semantics(liveRegion: true, child: Text(success)),
                        ],
                        const SizedBox(height: 20),
                        FilledButton(
                          // przycisk pozostaje nieaktywny w trakcie akcji
                          onPressed: _busy ? null : _submit,
                          child: Text(_busy ? 'Proszę czekać…' : _mode.action),
                        ),
                        if (_mode == _AuthForm.signIn) ...[
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () => _changeMode(_AuthForm.reset),
                            child: const Text('Nie pamiętasz hasła?'),
                          ),
                          OutlinedButton(
                            onPressed: _busy
                                ? null
                                : () => _changeMode(_AuthForm.register),
                            child: const Text('Utwórz konto'),
                          ),
                        ] else
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () => _changeMode(_AuthForm.signIn),
                            child: const Text('Wróć do logowania'),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
