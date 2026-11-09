import 'package:flutter/material.dart';

import '../../services/auth_service.dart';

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

  final AuthService auth;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  final _form = GlobalKey<FormState>();
  _AuthForm _mode = _AuthForm.signIn;
  bool _showPassword = false;
  bool _showConfirmation = false;
  bool _busy = false;
  String? _error;
  String? _success;

  void _changeMode(_AuthForm mode) {
    FocusScope.of(context).unfocus();
    _password.clear();
    _confirmation.clear();
    setState(() {
      _mode = mode;
      _showPassword = false;
      _showConfirmation = false;
      _error = null;
      _success = null;
    });
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
      _success = null;
    });
    try {
      final email = _email.text.trim();
      switch (_mode) {
        case _AuthForm.signIn:
          await widget.auth.signIn(email, _password.text);
        case _AuthForm.register:
          await widget.auth.register(email, _password.text);
        case _AuthForm.reset:
          await widget.auth.resetPassword(email);
          if (mounted) {
            setState(
              () => _success = 'Jeśli konto istnieje, otrzymasz wiadomość z linkiem do zmiany hasła. Sprawdź także folder spam.',
            );
          }
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is AuthFailure
            ? error.message
            : AuthFailure.unavailable.message;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'Wpisz adres e-mail.';
    return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)
        ? null
        : AuthFailure.invalidEmail.message;
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) return 'Wpisz hasło.';
    if (_mode == _AuthForm.register && value.runes.length < 6) {
      return 'Hasło musi mieć co najmniej 6 znaków.';
    }
    return null;
  }

  String? _validateConfirmation(String? value) {
    if (value == null || value.isEmpty) return 'Powtórz hasło.';
    return value == _password.text ? null : 'Hasła nie są takie same.';
  }

  Widget _passwordField({bool confirmation = false}) {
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

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isReset = _mode == _AuthForm.reset;
    return PopScope(
      canPop: _mode == _AuthForm.signIn && !_busy,
      onPopInvokedWithResult: (didPop, _) {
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
                              if (!isReset) ...[
                                const SizedBox(height: 16),
                                _passwordField(),
                              ],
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
