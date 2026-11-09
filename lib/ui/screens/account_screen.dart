import 'package:flutter/material.dart';

import '../../services/auth_service.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({
    required this.email,
    required this.onSignOut,
    super.key,
  });

  final String? email;
  final Future<void> Function() onSignOut;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  bool _busy = false;
  String? _error;

  Future<void> _signOut() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSignOut();
      // Ekran usuwa AuthGate po zdarzeniu authStateChanges().
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error is AuthFailure
            ? error.message
            : AuthFailure.unavailable.message;
      });
    }
  }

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
                SelectableText(widget.email ?? 'Brak adresu e-mail'),
                const SizedBox(height: 24),
                if (_error case final error?) ...[
                  Semantics(liveRegion: true, child: Text(error)),
                  const SizedBox(height: 12),
                ],
                FilledButton(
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
