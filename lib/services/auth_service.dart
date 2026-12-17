// tutaj opisujemy co ma umieć logowanie i jakie błędy pokazujemy użytkownikowi

// identyfikatory wybierają plik dziennika a adres email trafia na ekran konta
typedef AuthAccount = ({String projectId, String uid, String? email});

// ekrany wywołują te funkcje bez bezpośredniego odwołania do firebase
abstract interface class AuthService {
  // ekran startowy dostaje nowe konto albo null po wylogowaniu
  Stream<AuthAccount?> get session;
  // loguje na istniejące konto
  Future<void> signIn(String email, String password);
  // zakłada nowe konto
  Future<void> register(String email, String password);
  // wysyła wiadomość do zmiany hasła
  Future<void> resetPassword(String email);
  // wylogowuje z konta
  Future<void> signOut();
}

// każda znana sytuacja ma własny tekst do wyświetlenia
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
