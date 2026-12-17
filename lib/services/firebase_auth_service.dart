// tutaj łączymy logowanie w aplikacji z firebase

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';

import 'auth_service.dart';

// ta klasa wykonuje w firebase to czego ekran potrzebuje do logowania
class FirebaseAuthService implements AuthService {
  FirebaseAuthService(this._auth);

  // to połączenie obsługuje konta w wybranym projekcie firebase
  final FirebaseAuth _auth;

  // uruchamia firebase i przygotowuje usługę logowania, 
  static Future<AuthService> initialize() async {
    try {
      // wczytujemy ustawienia projektu firebase, uruchamianie firebase w aplikacji, komunikajca
      final app = await Firebase.initializeApp();
      // pobieramy logowanie dla właśnie uruchomionego projektu
      return FirebaseAuthService(FirebaseAuth.instanceFor(app: app));
    } on FirebaseException catch (error) {
      // sprawdzamy czy powodem błędu są brakujące ustawienia firebase
      throw switch (error.code) {
        'no-app' ||
        'no-options' ||
        'not-initialized' => AuthFailure.configuration,
        _ => AuthFailure.unavailable,
      };
    } on PlatformException catch (error) {
      // android zgłasza brak plików ustawień jako błąd platformy
      if (error.message?.contains(
            'Failed to load FirebaseOptions from resource',
          ) ??
          false) {
        throw AuthFailure.configuration;
      }
      // dla pozostałych błędów platformy pokazujemy ogólny komunikat
      throw AuthFailure.unavailable;
    }
  }

  // przekazuje zmiany zalogowanego konta do aplikacji, komunikacja_3
  @override
  //mechanizm informaujące aplikacje o stanie logowania
  Stream<AuthAccount?> get session => _auth.authStateChanges().map(
    // firebase daje null jeśli nikt nie jest zalogowany
    (user) => user == null
        ? null
        : (
            // projekt i numer użytkownika posłużą do wybrania pliku bazy
            projectId: _auth.app.options.projectId,
            uid: user.uid,
            // adres pokazujemy na ekranie konta
            email: user.email,
          ),
  );

  // loguje przez firebase za pomocą adresu email i hasła, komunikacja_2
  @override
  Future<void> signIn(String email, String password) => _perform(() async {
    // oddajemy sprawdzanie adresu i hasła do firebase, wywołanie firebase które obsługuje owierzytelnianie z serwerem
    await _auth.signInWithEmailAndPassword(email: email, password: password);
  });

  // tworzy nowe konto w firebase
  @override
  Future<void> register(String email, String password) => _perform(() async {
    // firebase tworzy konto i od razu loguje użytkownika
    await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
  });

  // wysyła po polsku link do ustawienia nowego hasła
  @override
  Future<void> resetPassword(String email) => _perform(() async {
    // ustawiamy polski język wiadomości z linkiem
    await _auth.setLanguageCode('pl');
    try {
      // wysyłamy prośbę o zmianę hasła na podany adres
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (error) {
      // pokazujemy tę samą odpowiedź nawet gdy podany adres nie ma konta
      // pozostałe błędy przekazujemy do wspólnej obsługi
      if (error.code != 'user-not-found') rethrow;
    }
  });

  // kończy zalogowaną sesję w firebase
  @override
  Future<void> signOut() => _perform(_auth.signOut);

  // wykonuje akcję i zamienia błędy firebase na komunikaty aplikacji
  Future<void> _perform(Future<void> Function() action) async {
    try {
      // uruchamiamy wybraną akcję jak logowanie lub rejestracja
      await action();
    } on FirebaseAuthException catch (error) {
      // używamy kodu z firebase żeby wybrać komunikat aplikacji
      throw switch (error.code) {
        'invalid-email' => AuthFailure.invalidEmail,
        // te kody oznaczają problem z danymi logowania
        'invalid-credential' ||
        'invalid-login-credentials' ||
        'wrong-password' ||
        'user-not-found' => AuthFailure.invalidCredentials,
        // te kody oznaczają że hasło nie spełnia wymagań
        'weak-password' ||
        'password-does-not-meet-requirements' => AuthFailure.weakPassword,
        'email-already-in-use' => AuthFailure.existingAccount,
        'user-disabled' => AuthFailure.disabledAccount,
        'network-request-failed' => AuthFailure.offline,
        'timeout' || 'deadline-exceeded' => AuthFailure.timeout,
        'too-many-requests' => AuthFailure.tooManyAttempts,
        // te kody wskazują na problem z ustawieniami logowania
        'operation-not-allowed' ||
        'configuration-not-found' ||
        'invalid-api-key' ||
        'app-not-authorized' => AuthFailure.configuration,
        // dla nieznanego kodu mamy ogólny komunikat
        _ => AuthFailure.unavailable,
      };
    } catch (_) {
      throw AuthFailure.unavailable;
    }
  }
}

//komunikacja z photon geocodig_service
//komunikacja z sqlite refueling_repository