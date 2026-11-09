import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';

import 'auth_service.dart';

class FirebaseAuthService implements AuthService {
  FirebaseAuthService(this._auth);

  final FirebaseAuth _auth;

  static Future<AuthService> initialize() async {
    try {
      final app = await Firebase.initializeApp();
      return FirebaseAuthService(FirebaseAuth.instanceFor(app: app));
    } on FirebaseException catch (error) {
      throw switch (error.code) {
        'no-app' ||
        'no-options' ||
        'not-initialized' => AuthFailure.configuration,
        _ => AuthFailure.unavailable,
      };
    } on PlatformException catch (error) {
      // Firebase Core na Androidzie zgłasza brak zasobów jako PlatformException.
      if (error.message?.contains(
            'Failed to load FirebaseOptions from resource',
          ) ??
          false) {
        throw AuthFailure.configuration;
      }
      throw AuthFailure.unavailable;
    }
  }

  @override
  Stream<AuthAccount?> get session => _auth.authStateChanges().map(
    (user) => user == null
        ? null
        : (
            projectId: _auth.app.options.projectId,
            uid: user.uid,
            email: user.email,
          ),
  );

  @override
  Future<void> signIn(String email, String password) => _perform(() async {
    await _auth.signInWithEmailAndPassword(email: email, password: password);
  });

  @override
  Future<void> register(String email, String password) => _perform(() async {
    await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
  });

  @override
  Future<void> resetPassword(String email) => _perform(() async {
    await _auth.setLanguageCode('pl');
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (error) {
      // Identyczny komunikat także wtedy, gdy projekt ujawnia brak konta.
      if (error.code != 'user-not-found') rethrow;
    }
  });

  @override
  Future<void> signOut() => _perform(_auth.signOut);

  Future<void> _perform(Future<void> Function() action) async {
    try {
      await action();
    } on FirebaseAuthException catch (error) {
      throw switch (error.code) {
        'invalid-email' => AuthFailure.invalidEmail,
        'invalid-credential' ||
        'invalid-login-credentials' ||
        'wrong-password' ||
        'user-not-found' => AuthFailure.invalidCredentials,
        'weak-password' ||
        'password-does-not-meet-requirements' => AuthFailure.weakPassword,
        'email-already-in-use' => AuthFailure.existingAccount,
        'user-disabled' => AuthFailure.disabledAccount,
        'network-request-failed' => AuthFailure.offline,
        'timeout' || 'deadline-exceeded' => AuthFailure.timeout,
        'too-many-requests' => AuthFailure.tooManyAttempts,
        'operation-not-allowed' ||
        'configuration-not-found' ||
        'invalid-api-key' ||
        'app-not-authorized' => AuthFailure.configuration,
        _ => AuthFailure.unavailable,
      };
    } catch (_) {
      throw AuthFailure.unavailable;
    }
  }
}
