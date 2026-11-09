import 'package:flutter/material.dart';

import 'services/firebase_auth_service.dart';
import 'ui/screens/auth_gate.dart';

void main() {
  runApp(const AuthGate(initialize: FirebaseAuthService.initialize));
}
