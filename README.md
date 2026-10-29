# FuelTrack

Dziennik tankowań i kosztów eksploatacji samochodu na przedmiot Technologie Mobilne.
Główna platforma: Android. Zachowany projekt iOS.

Etap 2 (2A, 2B i 2C) został zakończony i zweryfikowany: formatowanie 25 plików
bez zmian, analiza bez problemów, wszystkie 25 testów zakończone powodzeniem.
Obecna wersja zawiera kompletny interfejs bez trwałego zapisu. Etap 3 wymaga
osobnego zatwierdzenia każdej części i nie został rozpoczęty.

## Etap 1 — konfiguracja

Projekt znajduje się bezpośrednio w `Dziennik_paliw`. Nazwa techniczna:
`fueltrack`; nazwa wyświetlana na Androidzie i iOS: **FuelTrack**.

Zakres zakończonego etapu 1:

- minimalny ekran startowy po polsku;
- Material Design 3, wspólny motyw i polska lokalizacja elementów Material;
- konfiguracja projektów Android i iOS;
- testy uruchomienia, lokalizacji i małego ekranu z powiększonym tekstem;
- lokalne repozytorium Git na gałęzi `main`.

Etap 1 zakończony: aplikacja została zbudowana, zainstalowana i uruchomiona
na emulatorze Android 17 (API 37). Końcowa analiza i oba testy przeszły poprawnie.

## Etap 2A — pulpit i dolna nawigacja

- Pulpit z kartą miesięcznych wydatków, kartami spalania i kosztu 100 km oraz
  stanem pustym ostatniego tankowania.
- Wydatki `0,00 zł` oznaczają pusty dziennik. Karty spalania i kosztu pokazują
  `—` oraz wyjaśnienie braku danych. Nie zapisujemy fikcyjnych tankowań.
- Dolna nawigacja: Pulpit, Historia, Statystyki. Przełączanie zachowuje
  przewinięcie pulpitu; systemowy Wstecz z pozostałych zakładek wraca na pulpit.
- „Dodaj tankowanie” otwiera osobny ekran z przyciskiem powrotu; w etapie 2B
  zastąpiono widok zastępczy formularzem.
- Odnośnik „Zobacz historię” na pulpicie przełącza zakładkę. Widoki zastępcze
  historii i statystyk zastąpiono docelowymi ekranami w etapie 2C.
- Układ jest przewijany, ogranicza szerokość treści na dużych ekranach i układa
  karty jedna pod drugą na małych ekranach lub przy powiększonym tekście.
- Wszystkie kolory pochodzą z `ColorScheme`; wspólny motyw przyjmuje jasność,
  przygotowując strukturę pod późniejszy tryb ciemny. Obecnie używamy jasnego motywu.
- Bez nowych zależności, bazy, GPS, API, formularza i rzeczywistych obliczeń.

## Etap 2B — formularz tankowania

- Data i godzina są domyślnie bieżące; działają polski kalendarz i wybór godziny
  w formacie 24-godzinnym.
- Pola: przebieg (km), rodzaj paliwa (Benzyna / Diesel / LPG), ilość paliwa (l),
  cena za litr (PLN/l), przełącznik „Tankowanie do pełna”, opcjonalna stacja i notatka.
- Pola liczbowe mają klawiaturę numeryczną, a ilość i cena akceptują przecinek.
  Kropka jest zamieniana na przecinek. Jest to obsługa wpisywania, nie pełna
  walidacja danych, która powstanie wraz z zapisem w etapie 3.
- Koszt pozostaje oznaczony `— zł`. „Zapisz tankowanie” i „Pobierz lokalizację”
  są nieaktywne. Nie powstały baza, obliczenia, GPS ani API.
- Formularz jest przewijany, reaguje na klawiaturę i powiększenie tekstu.
  Przeciągnięcie treści lub przycisk „Ukryj klawiaturę” zamyka klawiaturę.
- `RefuelingFormScreen(initialValues: ...)` przyjmuje wartości początkowe i pokazuje
  tytuł „Edytuj tankowanie” oraz nieaktywny przycisk „Zapisz zmiany”. Ten tryb
  sprawdzono w testach; dostęp z historii dołączymy w późniejszym etapie.
- Wartości są przechowywane tylko podczas otwarcia formularza. Powrót do pulpitu
  odrzuca je; ponowne otwarcie pokazuje pusty formularz z bieżącą datą i godziną.
- Nie dodano zależności ani przykładowych wpisów w aplikacji.

## Etap 2C — historia, szczegóły i statystyki

- Historia w normalnie uruchomionej aplikacji jest pusta i zawiera przycisk
  „Dodaj tankowanie”, otwierający działający formularz etapu 2B.
- Przygotowano listę sortowaną od najnowszego tankowania, grupowaną według miesięcy.
  Karty pokazują datę i godzinę, stację lub paliwo, koszt, litry, przebieg i oznaczenie
  „Do pełna”. Lista buduje karty w miarę przewijania i nie modyfikuje źródła danych.
- Karta otwiera szczegóły ze wszystkimi informacjami, także opcjonalną notatką,
  adresem i współrzędnymi. Braki danych mają czytelne komunikaty. „Edytuj” i „Usuń”
  pozostają nieaktywne i nie wykonują żadnej operacji.
- Statystyki zawierają sumy ogólne, wybór miesiąca i roku, miesięczne wydatki i liczbę
  tankowań oraz sekcję spalania i kosztu 100 km. Sumy pustego dziennika wynoszą zero,
  nieznane wskaźniki mają `—`. Wyjaśnienie opisuje metodę tankowań do pełna.
- Wybrany miesiąc i przewinięcie są zachowane podczas zmiany zakładek w otwartej
  aplikacji. Anulowanie wyboru miesiąca nie zmienia poprzedniej wartości.
- `RefuelingViewData` przechowuje wyłącznie dane prezentacyjne, z już sformatowanymi
  wartościami. Model bazy i obliczenia dołączymy w kolejnych etapach.
- Przykładowe wpisy są wyłącznie w `test/fixtures/`. Nie są importowane przez kod
  aplikacji. Testy weryfikują listę i szczegóły; w działającej aplikacji pozostaje
  pusta historia, więc szczegóły nie są jeszcze dostępne z rzeczywistego wpisu.
- Zachowano pulpit, formularz, Material Design 3, kolory z motywu i trzy zakładki.
  Nie dodano bibliotek, wykresów, SQLite, GPS, API, CRUD ani obliczeń spalania.

Etap 3 wymaga osobnego potwierdzenia i nie został rozpoczęty.

## Środowisko

Zweryfikowane 29.10.2026:

- Flutter **3.47.8**, stable;
- Dart **3.13.7**, dołączony do Fluttera;
- Git **2.55.0.windows.3**;
- Android SDK: platforma **android-37.0**, Build-Tools **36.0.0**;
- emulator Android **17 (API 37)**, urządzenie `emulator-5554`;
- Java używana przez Fluttera: **25.0.4**, JBR dołączony do Android Studio;
- systemowa Java: **17.0.20.1**, Eclipse Temurin.

`flutter doctor -v` potwierdził poprawną konfigurację Fluttera i narzędzi Androida
oraz zaakceptowane licencje SDK. Zgłasza jedynie brak Visual Studio dla aplikacji
Windows; nie jest ono wymagane dla docelowego Androida.

Flutter zainstalowano z oficjalnej gałęzi stable w
`C:\Users\karol\develop\flutter`. Katalog `bin` dodano do PATH użytkownika.
Otwórz nowy terminal, aby odczytać zmianę; edytor może wymagać restartu.
SDK pozostaje poza repozytorium.

Bezpośrednie zależności aplikacji: Flutter i `flutter_localizations` z SDK.
Zależności programistyczne: `flutter_test`, `flutter_lints`.
`intl` jest zależnością pośrednią lokalizacji. Przechowujemy `pubspec.lock`
w Git dla powtarzalności instalacji.

## Struktura

```text
lib/
  main.dart                    # punkt wejścia
  app.dart                     # konfiguracja aplikacji i języka
  ui/
    screens/home_shell.dart    # zakładki i otwieranie widoku dodawania
    screens/dashboard_screen.dart # pulpit bez tankowań
    screens/refueling_form_screen.dart # formularz dodawania i edycji
    screens/history_screen.dart # historia, grupy miesięcy i stan pusty
    screens/refueling_details_screen.dart # szczegóły wpisu
    screens/statistics_screen.dart # statystyki bez danych i wybór miesiąca
    view_data/refueling_view_data.dart # dane prezentacyjne wpisu
    forms/refueling_form_values.dart # początkowe wartości interfejsu
    forms/decimal_input_formatter.dart # polski separator dziesiętny
    widgets/page_heading.dart # wspólny nagłówek ekranów
    widgets/refueling_history_card.dart # karta tankowania w historii
    widgets/month_picker_dialog.dart # wybór miesiąca i roku
    widgets/summary_metric_card.dart # karta wskaźnika lub pustej wartości
    widgets/refueling_form_section.dart # sekcje i układ pól
    widgets/refueling_number_field.dart # pole numeryczne
    widgets/form_picker_button.dart # wybór daty lub godziny
    widgets/refueling_form_previews.dart # koszt i nieaktywna lokalizacja
    theme/app_theme.dart       # motyw Material Design 3
test/
  app_test.dart                # testy interfejsu
  refueling_form_test.dart     # kontrolki i tryb edycji formularza
  decimal_input_formatter_test.dart # separator dziesiętny
  history_statistics_test.dart # historia, szczegóły, statystyki i nawigacja
  fixtures/refueling_entries.dart # wpisy wyłącznie do testów
android/                       # projekt Androida
ios/                           # projekt iOS na przyszłość
```

Pozostałe katalogi będą dodawane wraz z funkcjonalnościami.
Tymczasowy identyfikator aplikacji: `pl.edu.fueltrack.fueltrack`.

## Weryfikacja

W PowerShell, w katalogu projektu:

```powershell
flutter --version
flutter doctor -v
flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

Jeżeli terminal nie odczytał jeszcze nowego PATH:

```powershell
& 'C:\Users\karol\develop\flutter\bin\flutter.bat' doctor -v
```

Wyniki wykonanych sprawdzeń:

| Sprawdzenie | Wynik |
| --- | --- |
| Pobranie zależności | Poprawne |
| Formatowanie | 25 plików, poprawne |
| `flutter analyze --no-pub` | Brak problemów |
| `flutter test --no-pub` | 25 testów przeszło |
| Urządzenia Android | Emulator Android 17 (API 37), `emulator-5554` |
| `flutter run -d emulator-5554 --debug --no-pub --no-resident` | Zbudowano APK, zainstalowano i uruchomiono aplikację |

Testy widgetów działają na komputerze; dodatkowo wykonano powyższą próbę na Androidzie.
Testy etapu 2A obejmują pusty pulpit, polską lokalizację, przełączanie zakładek,
powrót systemowy, otwieranie widoku dodawania, zachowanie przewinięcia oraz układy
320×480 z dwukrotnie powiększonym tekstem, 640×320 i 1024×800.
Po uruchomieniu etapu 2A sprawdzono również wygląd pulpitu na zrzucie ekranu emulatora.
Etap 2B dodatkowo sprawdzono na emulatorze. Testy obejmują wartości domyślne,
tryb edycji, zmianę daty i godziny oraz anulowanie wyboru, paliwo i pełny bak,
polski separator dziesiętny, nieaktywne przyciski oraz notatkę z otwartą klawiaturą.
Etap 2C obejmuje dodatkowe 10 testów: pustą historię i przejście do formularza,
sortowanie i grupowanie miesięcy, otwieranie szczegółów i powrót, komplet i brak
opcjonalnych danych, nieaktywne działania, stany puste statystyk, wybór miesiąca
i roku oraz anulowanie, zachowanie miesiąca po zmianie zakładki i responsywność.
Na emulatorze Android 17 sprawdzono puste stany, przełączanie zakładek, formularz
z historii i zmianę miesiąca. Listę i szczegóły oceniono dodatkowo na podglądach
wyrenderowanych w środowisku testowym, bez wprowadzania wpisów do aplikacji.
APK znajduje się w `build/app/outputs/flutter-apk/app-debug.apk` i jest pomijane
przez Git. Projekt iOS nie był uruchamiany ani budowany na Windows.

## Konfiguracja Androida na nowym komputerze

Na obecnym komputerze Android Studio, SDK i emulator są już skonfigurowane.
Poniższe kroki służą odtworzeniu środowiska na nowym komputerze.

1. Zainstaluj [Android Studio](https://developer.android.com/studio) i przejdź
   pierwszą konfigurację Android SDK.
2. W SDK Manager zainstaluj platformę Android API 37, SDK Build-Tools,
   Platform-Tools i Command-line Tools (latest). Dla emulatora dodaj Android
   Emulator i obraz systemu. Pozostałe składniki wymagane przez Gradle mogą
   zostać pobrane przy pierwszym budowaniu.
3. Jeżeli Flutter nie wykryje SDK, wskaż jego faktyczny katalog, np.:

   ```powershell
   flutter config --android-sdk "$env:LOCALAPPDATA\Android\Sdk"
   ```

4. Przeczytaj i zaakceptuj wymagane licencje, po czym sprawdź diagnostykę:

   ```powershell
   flutter doctor --android-licenses
   flutter doctor -v
   ```

5. W Device Manager utwórz i uruchom emulator albo podłącz telefon przez USB,
   włącz debugowanie USB i zaakceptuj autoryzację na telefonie.
6. Uruchom aplikację, zastępując `ID_URZADZENIA` identyfikatorem z pierwszego polecenia:

   ```powershell
   flutter devices
   flutter run -d ID_URZADZENIA
   ```

Sprawdź nazwę FuelTrack pod ikoną oraz pulpit z kwotą `0,00 zł` i dwoma znakami `—`.
Przewiń do pustej karty ostatniego tankowania. Przetestuj trzy zakładki,
odnośnik „Zobacz historię” oraz przycisk „Dodaj tankowanie” i powrót z niego.
Obróć ekran i zwiększ systemową czcionkę. Treść powinna pozostać czytelna
i przewijalna przy małej wysokości ekranu.

Samodzielne sprawdzenie etapu 2B:

1. Wybierz „Dodaj tankowanie” na pulpicie.
2. Zmień datę i godzinę, wybierz Diesel lub LPG i przełącz „Tankowanie do pełna”.
3. Wpisz przebieg, ilość paliwa z przecinkiem oraz cenę z kropką. Kropka powinna
   zmienić się w przecinek, a jednostki mają być widoczne również w pustych polach.
4. Przewiń do nazwy stacji i notatki. Sprawdź przewijanie i ukrywanie klawiatury.
5. Sprawdź `— zł`, nieaktywne „Pobierz lokalizację” i „Zapisz tankowanie”.
6. Wróć strzałką na pulpit. Ponownie otwarty formularz ma być pusty, a pulpit
   nadal pokazywać brak tankowań.

Samodzielne sprawdzenie etapu 2C:

1. Przełącz kolejno Pulpit → Historia → Statystyki. Historia ma pokazywać
   „Jeszcze bez wpisów”, a statystyki zerowe sumy pustego dziennika.
2. W Historii naciśnij „Dodaj tankowanie” i wróć strzałką. Historia pozostaje pusta.
3. W Statystykach wybierz inny miesiąc i rok; po potwierdzeniu etykieta ma się zmienić.
   Sprawdź też anulowanie wyboru i zachowanie miesiąca po zmianie zakładki.
4. Przewiń do „Spalanie i koszty”: oba wskaźniki mają `—` z jednostkami, a pod nimi
   znajduje się opis metody pełnych tankowań.
5. Sprawdź większą czcionkę i obrót ekranu. Listę z wpisami i szczegóły możesz
   zweryfikować testami, bez dodawania danych do aplikacji:

   ```powershell
   flutter test test/history_statistics_test.dart
   ```

Uruchomienie na bieżącym emulatorze:

```powershell
flutter run -d emulator-5554
```

Po skonfigurowaniu SDK możesz zbudować testowe APK:

```powershell
flutter build apk --debug
```

Wynik: `build/app/outputs/flutter-apk/app-debug.apk`.

Instrukcje oficjalne:
[Android](https://docs.flutter.dev/platform-integration/android/setup),
[instalacja Fluttera](https://docs.flutter.dev/install/manual).

## iOS

Zachowano projekt iOS z nazwą FuelTrack. Uruchamianie i budowanie wymaga macOS
i Xcode: [instrukcja Fluttera](https://docs.flutter.dev/platform-integration/ios/setup).
