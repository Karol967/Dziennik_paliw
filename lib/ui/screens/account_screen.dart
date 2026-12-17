// tutaj pokazujemy adres email zalogowanej osoby i przycisk wylogowania

import 'package:flutter/material.dart';

import '../../services/auth_service.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({
    required this.email,
    required this.onSignOut,
    super.key,
  });

  final String? email;
  // funkcję wylogowania przekazuje ekran startowy
  final Future<void> Function() onSignOut;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  bool _busy = false;
  String? _error;

  // wylogowuje z konta i pokazuje komunikat jeśli coś pójdzie nie tak
  Future<void> _signOut() async {
    // pomijamy kolejne kliknięcie jeśli trwa wylogowanie
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // wywołujemy usługę dla zalogowanego konta
      await widget.onSignOut();
      // po wylogowaniu ekran startowy sam przełączy nas na logowanie
    } catch (error) {
      // jeśli ekran już zniknął nie zmieniamy jego stanu
      if (!mounted) return;
      setState(() {
        // po błędzie umożliwiamy ponowną próbę wylogowania
        _busy = false;
        _error = error is AuthFailure
            ? error.message
            : AuthFailure.unavailable.message;
      });
    }
  }

  // pokazuje dane konta i stan przycisku wylogowania
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Moje konto')),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Zalogowany adres e-mail'),
                const SizedBox(height: 8),
                // adres można zaznaczyć i skopiować
                SelectableText(widget.email ?? 'Brak adresu e-mail'),
                const SizedBox(height: 24),
                if (_error case final error?) ...[
                  Semantics(liveRegion: true, child: Text(error)),
                  const SizedBox(height: 12),
                ],
                FilledButton(
                  // przycisk jest wyłączony do zakończenia próby
                  onPressed: _busy ? null : _signOut,
                  child: Text(_busy ? 'Wylogowywanie…' : 'Wyloguj się'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
