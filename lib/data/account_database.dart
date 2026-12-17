// tutaj powstaje osobna nazwa pliku bazy dla każdego konta

import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../services/auth_service.dart';

// tworzy nazwę bazy na podstawie identyfikatora projektu i użytkownika
String accountDatabaseName(AuthAccount account) {
  // do nazwy potrzebujemy obu identyfikatorów
  if (account.projectId.isEmpty || account.uid.isEmpty) {
    throw ArgumentError('Wymagany identyfikator projektu i konta.');
  }
  // zapisujemy identyfikator projektu i użytkownika jako osobne elementy jednej listy
  final identity = jsonEncode([account.projectId, account.uid]);
  // robimy z listy stały skrót żeby nazwa pliku nie zawierała surowych identyfikatorów
  final hash = sha256.convert(utf8.encode(identity));
  // to samo konto w tym samym projekcie zawsze trafi do tego samego pliku
  return 'fueltrack_account_$hash.db';
}
