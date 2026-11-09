typedef AuthAccount = ({String projectId, String uid, String? email});

abstract interface class AuthService {
  Stream<AuthAccount?> get session;
  Future<void> signIn(String email, String password);
  Future<void> register(String email, String password);
  Future<void> resetPassword(String email);
  Future<void> signOut();
}

enum AuthFailure implements Exception {
  invalidEmail('Podaj poprawny adres e-mail.'),
  invalidCredentials('Adres e-mail lub hasło są nieprawidłowe.'),
  weakPassword('Hasło jest zbyt słabe. Wybierz silniejsze hasło.'),
  existingAccount(
    'Dla tego adresu istnieje już konto. Zaloguj się lub zresetuj hasło.',
  ),
  disabledAccount('To konto jest zablokowane.'),
  offline(
    'Nie udało się połączyć z usługą logowania. Sprawdź internet i spróbuj ponownie.',
  ),
  timeout('Przekroczono czas oczekiwania. Spróbuj ponownie.'),
  tooManyAttempts('Zbyt wiele prób. Odczekaj chwilę i spróbuj ponownie.'),
  configuration(
    'Logowanie wymaga konfiguracji projektu Firebase i włączenia dostawcy Email/Password.',
  ),
  unavailable('Usługa logowania jest chwilowo niedostępna. Spróbuj ponownie.');

  const AuthFailure(this.message);
  final String message;
}
