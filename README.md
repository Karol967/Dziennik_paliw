# FuelTrack

Dziennik tankowań i kosztów eksploatacji samochodu na przedmiot Technologie Mobilne.
Główna platforma: Android. Zachowany projekt iOS.

## Etap 1 — konfiguracja

Projekt znajduje się bezpośrednio w `Dziennik_paliw`. Nazwa techniczna:
`fueltrack`; nazwa wyświetlana na Androidzie i iOS: **FuelTrack**.

Obecny zakres:

- minimalny ekran startowy po polsku;
- Material Design 3, wspólny motyw i polska lokalizacja elementów Material;
- konfiguracja projektów Android i iOS;
- testy uruchomienia, lokalizacji i małego ekranu z powiększonym tekstem;
- lokalne repozytorium Git na gałęzi `main`.

Etap 1 zakończony: aplikacja została zbudowana, zainstalowana i uruchomiona
na emulatorze Android 17 (API 37). Końcowa analiza i oba testy przeszły poprawnie.

Baza, formularze, nawigacja, statystyki i GPS powstaną w kolejnych etapach.
Każdy kolejny etap wymaga osobnego potwierdzenia.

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
    screens/start_screen.dart  # minimalny ekran startowy
    theme/app_theme.dart       # motyw Material Design 3
test/
  app_test.dart                # testy interfejsu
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
| Formatowanie | 5 plików, bez wymaganych zmian |
| `flutter analyze --no-pub` | Brak problemów |
| `flutter test --no-pub` | 2 testy przeszły |
| Urządzenia Android | Emulator Android 17 (API 37), `emulator-5554` |
| `flutter run -d emulator-5554 --debug --no-pub --no-resident` | Zbudowano APK, zainstalowano i uruchomiono aplikację |

Testy widgetów działają na komputerze; dodatkowo wykonano powyższą próbę na Androidzie.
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

Sprawdź nazwę FuelTrack pod ikoną, tytuł FuelTrack i napis „Dziennik tankowań”.
Obróć ekran i zwiększ systemową czcionkę. Treść powinna pozostać czytelna
i przewijalna przy małej wysokości ekranu.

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
