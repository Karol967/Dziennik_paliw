// tutaj startuje aplikacja i otwiera ekran który sprawdza zalogowane konto

import 'package:flutter/material.dart';

import 'services/firebase_auth_service.dart';
import 'ui/screens/auth_gate.dart';

// uruchamia aplikację i przekazuje funkcję która przygotowuje logowanie w firebase
void main() {
  // runapp wyświetla pierwszy widok aplikacji
  // authgate uruchomi podaną funkcję firebase i wybierze ekran po sprawdzeniu sesji
  runApp(const AuthGate(initialize: FirebaseAuthService.initialize));
}
