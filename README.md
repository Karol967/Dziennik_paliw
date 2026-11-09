# FuelTrack

Dziennik tankowań i kosztów eksploatacji samochodu na przedmiot Technologie Mobilne.
Główna platforma: Android. Zachowany projekt iOS.

Etap 2 (2A, 2B i 2C) został zakończony i zweryfikowany: formatowanie 25 plików
bez zmian, analiza bez problemów, wszystkie 25 testów zakończone powodzeniem.
Obecna wersja zapisuje tankowania lokalnie w SQLite i odczytuje je w historii,
szczegółach oraz karcie ostatniego tankowania. Etap 3A zapisano w commicie `6fe1912`,
a etap 3B w `2c44531` (69 testów przed commitem). Etap 3C dodaje edycję, usuwanie
i walidację chronologii; zamknięto go commitem `1f04d5e` po przejściu 89 testów.
Etap 4A zawiera logikę kosztów i statystyk i jest zapisany w commicie `83f3e09`.
Etap 4B podłącza rzeczywiste wyniki do formularza, pulpitu, historii, szczegółów
i statystyk; zamknięto go commitem `6c13858` po przejściu 144 testów.
Etap 5A dodaje opcjonalną lokalizację na żądanie, zapisywaną z tankowaniem;
zamknięto go commitem `e1ffa84` po ponownym przejściu 183 testów.
Etap 5B dodaje pobieranie przybliżonego adresu przez HTTPS, ręczną edycję adresu
i obsługę błędów sieci, z zachowaniem działania dziennika offline;
zamknięto go commitem `d90b5fd` po przejściu 235 testów.
Etap 6 ogranicza budowanie i formatowanie kart historii oraz poprawia obsługę
spóźnionych operacji i zwalnianie strumienia HTTP. Raport pomiarów i testów
znajduje się w [docs/stage6-report.md](docs/stage6-report.md).
Etap 7 dodaje konta Firebase Authentication w projekcie `dziennik-tankowania`
i oddzielne dzienniki SQLite dla użytkowników. Konfigurację i uruchomienie
opisano w [instrukcji dla Androida](#konfiguracja-firebase-na-androidzie).
Obecny układ oraz turkusowy motyw aplikacji są zachowane.
Sekcje wcześniejszych etapów opisują ich historyczny zakres.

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

## Etap 3A — model, SQLite i repozytorium

- `Refueling` jest niemutowalnym modelem wszystkich pól tankowania, w tym
  opcjonalnej stacji, notatki, adresu i współrzędnych.
- `FuelType` przechowuje stabilne kody `petrol`, `diesel`, `lpg`, niezależne od
  polskich etykiet i kolejności enum. Obecne kontrolki formularza pozostają bez zmian.
- Ilość paliwa jest całkowitą liczbą mililitrów (`volumeMl`), a cena za litr
  całkowitą liczbą groszy (`pricePerLiterGrosz`): `42501` oznacza `42,501 l`,
  `649` oznacza `6,49 PLN/l`. Nie używamy `double` do tych pól.
- Moment tankowania zapisujemy jako UTC z dokładnością do milisekund, razem
  z przesunięciem strefy w minutach. Model zachowuje to przesunięcie przy odczycie.
- `AppDatabase` otwiera na żądanie `fueltrack.db` w katalogu danych aplikacji,
  współdzieli otwierane połączenie i obsługuje jego zamknięcie oraz ponowienie otwarcia.
- Schemat ma wersję 1. Migracje są wykonywane kolejno przez `onCreate`/`onUpgrade`
  w transakcji sqflite. Kolejna wersja wymaga zwiększenia `schemaVersion` i dopisania
  następnego `case` w `_migrate`. Nie zmieniamy już wydanych migracji.
- Nowszy schemat jest odrzucany bez kasowania danych. Błąd otwarcia nie blokuje
  późniejszej próby otwarcia tej samej instancji `AppDatabase`.
- `RefuelingRepository` zapewnia pełne CRUD i sortowanie
  `refueled_at_utc_ms DESC, id DESC`, także dla wpisów z tą samą datą i przebiegiem.

Kontrakt repozytorium:

| Metoda | Wynik |
| --- | --- |
| `create(refueling)` | Zwraca nowy obiekt z nadanym ID; wejściowy obiekt ma mieć `id == null`. |
| `getAll()` | Lista od najnowszego wpisu; pusta lista przy braku danych. |
| `getById(id)` | Wpis albo `null`, jeśli nie istnieje. |
| `update(refueling)` | `true` po aktualizacji, `false` dla nieistniejącego ID; nie tworzy wpisu. |
| `delete(id)` | `true` po usunięciu, `false` dla nieistniejącego ID. |

Niepoprawne ID i niepoprawne strukturalnie wartości modelu powodują `ArgumentError`.
Błędy operacji SQLite są przekazywane do wywołującego; nie zwracamy fałszywego sukcesu.

Tabela `refuelings`:

| Kolumna | Typ i ograniczenia |
| --- | --- |
| `id` | `INTEGER PRIMARY KEY`, dodatnie ID |
| `refueled_at_utc_ms` | `INTEGER NOT NULL`, zakres obsługiwany przez `DateTime` |
| `utc_offset_minutes` | `INTEGER NOT NULL`, od −840 do 840 |
| `odometer_km` | `INTEGER NOT NULL`, minimum 0 |
| `volume_ml` | `INTEGER NOT NULL`, większe od 0 |
| `price_per_liter_grosz` | `INTEGER NOT NULL`, większe od 0 |
| `fuel_type` | `TEXT NOT NULL`, wyłącznie `petrol`, `diesel`, `lpg` |
| `full_tank` | `INTEGER NOT NULL`, wyłącznie 0 lub 1 |
| `station_name`, `note`, `location_address` | Opcjonalne `TEXT` |
| `latitude` | Opcjonalne `REAL`, od −90 do 90 |
| `longitude` | Opcjonalne `REAL`, od −180 do 180 |

Współrzędne muszą być obie ustawione albo obie `NULL`. Adres jest niezależny
od współrzędnych. Model odrzuca także `NaN` i nieskończoności. SQL sprawdza typ
całkowity wymaganych pól liczbowych i zakresy przez `CHECK` oraz wymagane wartości
przez `NOT NULL`. Indeks `idx_refuelings_date` obejmuje datę i ID malejąco.
Koszt całkowity nie jest przechowywany jako niezależna wartość; obliczenia to etap 4.

Na zakończenie 3A warstwa danych nie była jeszcze podłączona do interfejsu.
Połączenie ekranów z bazą jest opisane poniżej w etapie 3B.

Testy 3A korzystają wyłącznie z baz w pamięci i własnych katalogów tymczasowych.
Test plikowy zamyka połączenie i tworzy nową instancję bazy dla tego samego pliku;
potwierdza trwałość wszystkich pól oraz późniejszej edycji i usunięcia.
Nie otwiera bazy rzeczywistej aplikacji. Komunikat o nowszej wersji bazy w logu testów
pochodzi z celowego testu odmowy obniżenia wersji; oczekiwany wynik to `All tests passed`.

## Etap 3B — zapis i odczyt tankowań

- Przycisk „Zapisz tankowanie” zapisuje przez `RefuelingRepository` i zamyka
  formularz dopiero po potwierdzeniu sukcesu przez SQLite.
- `RefuelingInput` oddziela walidację i konwersję od kontrolek. Obsługuje przecinek
  i kropkę, dokładne przeliczenie do ml/groszy bez `double` oraz zakres 64-bitowego
  INTEGER. Nie zaokrągla nadmiarowych miejsc: dopuszcza do 3 dla litrów i do 2 dla ceny.
- Wymagane pola, nieujemny całkowity przebieg, dodatnia ilość i cena oraz data/godzina
  są sprawdzane przy zapisie. Komunikaty pojawiają się pod odpowiednimi polami,
  a formularz przewija się do pierwszego błędu. Daty z przyszłości są odrzucane.
- Opcjonalna stacja i notatka są przycinane na brzegach; puste teksty zapisujemy
  jako `NULL`. Lokalizacja pozostaje nieaktywna i nie jest pobierana.
- Podczas zapisu przycisk i kontrolki są blokowane. Nie można ponownie wysłać
  tego samego formularza ani opuścić go w trakcie zapisu. Błąd zapisu nie zamyka
  formularza i nie usuwa wartości; można ponowić próbę.
- Jeden `RefuelingController` współdzieli stan ekranów. Wczytuje bazę raz przy starcie,
  po udanym zapisie dodaje zwrócony wpis do listy i powiadamia ekrany. Przełączanie
  zakładek i otwieranie szczegółów nie powoduje zbędnych odczytów SQLite.
- Pulpit i historia aktualizują się od razu po zapisie. Historia zachowuje grupowanie
  miesięcy i kolejność UTC/ID. Szczegóły pokazują wszystkie zapisane pola.
- `RefuelingViewMapper` formatuje jednostki oraz datę/godzinę w strefie zapisanego
  zdarzenia; nie oblicza kosztów. Dzięki temu zmiana strefy telefonu nie zmienia
  prezentowanej godziny tankowania.
- Podczas ładowania jest wskaźnik postępu. Błąd odczytu ma przycisk ponowienia
  i nie jest prezentowany jako pusta baza.
- Dla niepustego dziennika niewdrożone statystyki mają `—` i informację o późniejszej
  dostępności. Nie pokazujemy zerowych wydatków ani komunikatów o braku tankowań.
- „Edytuj”, „Usuń” i GPS pozostają nieaktywne. Nie dodano obliczeń, API ani kontroli
  chronologii przebiegu z etapu 3C. Nie resetujemy ani nie zasiewamy bazy użytkownika.
- Domyślny kontroler i baza należą do `HomeShell`, który zwalnia je przy usunięciu
  ekranu. W testach właścicielem wstrzykniętych zasobów jest osobny harness testowy.

### Testy na Androidzie

`integration_test/refueling_flow_test.dart` korzysta wyłącznie z pliku
`fueltrack_test_3b_<RUN>.db`, nigdy z `fueltrack.db`. Faza `create` przechodzi przez
formularz, zapis, pulpit, historię i szczegóły. Faza `verify` uruchamia nowy proces,
odczytuje zapisany wcześniej wpis i usuwa tylko plik tego konkretnego testu.

Używaj `--no-uninstall`: runner Fluttera domyślnie odinstalowuje aplikację po teście,
co usuwa jej dane. Wyłączenie tego zachowania jest niezbędne także do testu restartu.

```powershell
$testRun = Get-Date -Format yyyyMMddHHmmss
flutter test integration_test/refueling_flow_test.dart -d emulator-5554 --flavor integration --no-uninstall --dart-define=FUELTRACK_TEST_PHASE=create --dart-define=FUELTRACK_TEST_RUN=$testRun
flutter test integration_test/refueling_flow_test.dart -d emulator-5554 --flavor integration --no-uninstall --dart-define=FUELTRACK_TEST_PHASE=verify --dart-define=FUELTRACK_TEST_RUN=$testRun
flutter run -d emulator-5554
```

Obie fazy przeszły na Androidzie 17. Pomiędzy nimi dodatkowo zatrzymano proces
aplikacji poleceniem `am force-stop`. Przed pierwszym testem potwierdzono, że baza
użytkownika jeszcze nie istniała. Pierwszą próbę testu restartu powtórzono po wykryciu
domyślnego odinstalowania przez runner; poprawne uruchomienia używały `--no-uninstall`.

### Samodzielne sprawdzenie zapisu

1. Uruchom `flutter run -d emulator-5554` i wybierz „Dodaj tankowanie”.
2. Sprawdź puste wymagane pola i błędne wartości, a następnie wpisz własne dane.
   Litry mogą mieć do 3 miejsc po przecinku, cena do 2; przecinek i kropka działają.
3. Naciśnij „Zapisz tankowanie”. Formularz powinien się zamknąć, a ostatni wpis
   pojawić na pulpicie i w historii. Otwórz jego szczegóły.
4. Zamknij aplikację i uruchom ją ponownie bez odinstalowania i bez czyszczenia
   danych systemowych. Wpis powinien nadal być widoczny.
5. Koszt i statystyki pozostają `—`; GPS, edycja i usuwanie są jeszcze nieaktywne.

## Etap 3C — edycja, usuwanie i chronologia

- „Edytuj” otwiera ten sam formularz z zapisanymi wartościami i przyciskiem
  „Zapisz zmiany”. `update` zachowuje ID i aktualizuje istniejący rekord.
- ID, adres, współrzędne i przesunięcie strefy są zachowane. Formularz pokazuje
  istniejącą lokalizację, ale nie pobiera ani nie zmienia GPS. Bez zmiany daty
  i godziny zachowuje także pierwotne sekundy i milisekundy. Przy zmianie daty
  lub godziny używa zapisanego przesunięcia strefy wpisu.
- Strzałka Wstecz i systemowy powrót ostrzegają o niezapisanych zmianach zarówno
  przy dodawaniu, jak i edycji. Można kontynuować edycję albo odrzucić zmiany.
  Formularz bez zmian zamyka się bez ostrzeżenia.
- „Usuń” wymaga potwierdzenia z datą, godziną, stacją/paliwem, litrami i przebiegiem.
  Anulowanie nie zmienia danych. Po sukcesie szczegóły się zamykają. Usunięcie
  ostatniego wpisu przywraca stan pusty; usunięcie najnowszego pokazuje poprzedni
  wpis na pulpicie.
- Błąd bazy zachowuje formularz lub szczegóły i umożliwia ponowienie. Brak rekordu
  ma osobny komunikat i usuwa nieaktualny wpis z pamięci; nie tworzy nowego rekordu.
- Wspólna blokada kontrolera i blokady ekranów chronią przed powtórnym zapisem
  lub usunięciem. Podczas operacji nie można opuścić danego ekranu.
- `RefuelingValidation` porównuje przebieg według momentów UTC, niezależnie od
  kolejności dodania. Wpis historyczny musi pasować do wcześniejszych i późniejszych
  tankowań. Edytowany wpis jest wyłączony z porównań. Równe przebiegi są dozwolone.
  Przy identycznej dacie i godzinie nie narzucamy kolejności na podstawie ID.
- Błąd chronologii jest pod polem przebiegu. Podstawowa walidacja liczb i daty
  pozostaje aktywna; model i SQLite nadal sprawdzają zakresy i parę współrzędnych.
- Szczegóły obserwują aktualny wpis w kontrolerze, więc po edycji nie pokazują
  starej kopii. Aktualizacje pamięci następują po potwierdzeniu operacji przez bazę.
  CRUD nie wymaga ponownego odczytywania całej listy po każdej zmianie.
- Nie zmieniono schematu bazy ani nie dodano zależności. GPS, API, statystyki,
  koszt tankowania i spalanie pozostają poza zakresem.

### Izolowane testy Androida

Wariant `production` zachowuje identyfikator `pl.edu.fueltrack.fueltrack`, a wariant
`integration` ma `pl.edu.fueltrack.fueltrack.integration` i nazwę **FuelTrack Test**.
Android przydziela mu oddzielny katalog danych. Dodatkowo testy używają osobnych
plików `fueltrack_test_3c_<RUN>.db` i odmawiają pracy poza wariantem `integration`.
Gradle blokuje budowanie celu z `integration_test/` jako `production`, zanim
Flutter mógłby zainstalować taki APK. Nadal używamy `--no-uninstall`.
Konfigurację wariantów oparto na [dokumentacji Fluttera](https://docs.flutter.dev/deployment/flavors).

```powershell
$testRun = Get-Date -Format yyyyMMddHHmmss
flutter test integration_test/refueling_crud_test.dart -d emulator-5554 --flavor integration --no-uninstall --dart-define=FUELTRACK_TEST_PHASE=create --dart-define=FUELTRACK_TEST_RUN=$testRun
flutter test integration_test/refueling_crud_test.dart -d emulator-5554 --flavor integration --no-uninstall --dart-define=FUELTRACK_TEST_PHASE=verify --dart-define=FUELTRACK_TEST_RUN=$testRun
flutter test integration_test/refueling_crud_test.dart -d emulator-5554 --flavor integration --no-uninstall --dart-define=FUELTRACK_TEST_PHASE=empty --dart-define=FUELTRACK_TEST_RUN=$testRun
```

`create`: dwa wpisy z formularza, anulowanie usunięcia, usunięcie jednego wpisu,
edycja drugiego z zachowaniem ID, ostrzeżenie o niezapisanych zmianach.
`verify`: nowy proces odczytuje zapisaną edycję, usuwa pozostały wpis i sprawdza
puste ekrany. `empty`: kolejny nowy proces potwierdza trwałość usunięcia i usuwa
wyłącznie plik tego konkretnego testu. Każdy testowy przebieg ma mieć unikalne RUN.
Zwykłej aplikacji nie trzeba odinstalowywać ani czyścić jej danych.

Wszystkie trzy fazy etapu 3C przeszły na emulatorze Android 17 (API 37).
Pomiędzy fazami zatrzymywano tylko proces pakietu `.integration`. Przed testami
sprawdzono identyfikator APK, a SHA-256 rzeczywistej `fueltrack.db` przed i po
testach było identyczne. Nie odinstalowano zwykłej aplikacji ani nie czyszczono jej
danych. Posprzątano wyłącznie konkretne pliki baz testowych.
Automatyczne wpisywanie używa testowego kanału tekstowego Fluttera, aby zdarzenia
klawiatury emulatora nie nadpisywały wartości. SQLite pozostaje natywne.

### Samodzielny test CRUD

1. Uruchom `flutter run -d emulator-5554` (domyślnie `production`).
2. Dodaj własne tankowania. Przy wpisie historycznym sprawdź, czy przebieg
   mieści się pomiędzy tankowaniami sprzed i po jego dacie; równe wartości są poprawne.
3. Otwórz szczegóły → „Edytuj”. Zmień notatkę, stację lub litry i zapisz zmiany.
   Sprawdź szczegóły, historię oraz pulpit. Na liście nie powinno przybyć wpisów.
4. Zmień pole i naciśnij Wstecz. Sprawdź kontynuowanie edycji i odrzucenie zmian.
5. Wybierz „Usuń”, najpierw anuluj, potem potwierdź usunięcie wybranego wpisu.
6. Zamknij i uruchom ponownie aplikację bez odinstalowywania i czyszczenia danych.
   Edycje i usunięcia mają pozostać zapisane. Koszty i spalanie nadal mają `—`.

## Etap 4A — logika obliczeń

`lib/logic/fuel_statistics.dart` przyjmuje migawkę modeli `Refueling`.
Nie importuje Fluttera, bazy ani repozytorium i nie wykonuje żadnego zapisu.
Po zmianie, dodaniu lub usunięciu rekordu należy utworzyć nowy `FuelStatistics`
z aktualną listą. Poprzedni wynik pozostaje niezmieniony.
Na tym etapie kontroler i ekrany nie importują nowej logiki; koszty i wskaźniki
w aplikacji nadal pokazują dotychczasowe elementy zastępcze.

### Jednostki i zasady finansowe

- Kwoty zakupów są całkowitymi groszami, paliwo całkowitymi mililitrami.
  Iloczyny i sumy korzystają z `BigInt`, więc nie przepełniają się również
  przy wartościach dopuszczonych przez 64-bitowy INTEGER modelu i SQLite.
- Koszt tankowania: `volumeMl × pricePerLiterGrosz / 1000`, zaokrąglony
  **do pełnego grosza, połowa w górę**. Przykładowo 0,499 gr → 0 gr,
  0,500 gr → 1 gr, 1,500 gr → 2 gr. Model dopuszcza wyłącznie dodatnie ilości i ceny.
- Wydatki ogólne i miesięczne są sumą już zaokrąglonych kosztów poszczególnych
  tankowań. Nie zaokrąglamy ponownie sumy surowych iloczynów.
- Średnia cena za litr jest ważona ilością: `Σ(ml × cena gr/l) / Σml`.
  Nie dzielimy zaokrąglonych wydatków przez litry, bo mogłoby to zmienić wynik.
- `ExactRatio` przechowuje dokładny ułamek i umożliwia zaokrąglenie metodą
  `roundHalfUp(decimalPlaces: ...)`. Nie zamienia kwot na `double`.
  Średnia cena ma jednostkę gr/l; `roundHalfUp()` daje pełne grosze/litr.
  Spalanie ma jednostkę l/100 km; `roundHalfUp(decimalPlaces: 2)` daje setne tej jednostki.
- Wszystkie zakupy, także częściowe i różnych paliw, wchodzą do sum wydatków,
  ilości i liczby tankowań oraz do średniej ceny. Filtr miesiąca korzysta z roku
  i miesiąca w zapisanym przesunięciu strefy wpisu, a nie z aktualnej strefy telefonu.
  Filtr nie wpływa na globalne odcinki pomiaru spalania.

### Spalanie i szacunkowy koszt 100 km

1. Rekordy są sortowane rosnąco według momentów UTC, bez zmiany wejściowej listy.
2. Pierwsze pełne tankowanie rozpoczyna pomiar. Jego ilość i koszt są wyłączone.
3. Sumowane są wszystkie kolejne tankowania częściowe i pełne zamykające odcinek.
   Dystans to różnica przebiegów pełnych tankowań.
4. Każde zamykające pełne staje się początkiem następnego odcinka, bez ponownego
   wliczania jego paliwa. Otwartego końca po ostatnim pełnym nie uwzględniamy.
5. Średnie spalanie: `Σml / (10 × Σkm)` w l/100 km, czyli suma paliwa i dystansów
   poprawnych odcinków, a nie średnia arytmetyczna ich wskaźników.
6. Szacunkowy koszt: `100 × Σkosztów uzupełnień w gr / Σkm`, w gr/100 km.
   Używa rzeczywistych zapisanych cen każdego tankowania należącego do odcinka.
   Jest to **szacunek**, ponieważ nie znamy dokładnej ceny i składu paliwa
   pozostającego w baku na początku pomiaru. Odpowiedni wynik API jest nazwany
   `estimatedCostGroszPer100Km`; nie należy prezentować go jako dokładnego kosztu zużycia.

Odrzucane odcinki zachowują przyczynę w `MeasurementExclusion`:

- `mixedFuels`: różne paliwa w którymkolwiek wpisie odcinka, także w tankowaniu
  początkowym. Nie da się wiarygodnie przypisać wspólnego dystansu jednemu paliwu.
- `nonPositiveDistance`: dystans zerowy lub ujemny; nie dzielimy przez zero.
- `decreasingOdometer`: przebieg maleje wewnątrz odcinka, nawet gdy końcowa różnica jest dodatnia.
- `ambiguousTimestamp`: kilka tankowań ma identyczny moment. ID nie dowodzi
  ich fizycznej kolejności, więc odcinki dotykające takich wpisów są pomijane.

Po odrzuconym odcinku ostatnie pełne tankowanie nadal wyznacza nowy punkt startowy.
Paliwa z odrzuconego odcinka nie przenosimy do kolejnego. Równy przebieg przy
częściowym tankowaniu jest dozwolony, jeżeli cały odcinek ma dodatni dystans.
Brak co najmniej jednego poprawnego zamkniętego odcinka daje `null` dla spalania
i kosztu 100 km. Puste sumy zakupów wynoszą zero, a pusta średnia cena jest `null`.

**Ograniczenie wielu paliw:** nawet poprawnych, oddzielnych odcinków różnych
paliw nie łączymy w jedno spalanie l/100 km. Są dostępne osobno w `usableIntervals`,
ale wspólne spalanie jest `null`, gdy `measuredFuelTypes` zawiera więcej niż jedno paliwo.
Koszt w PLN można zsumować po rozłącznych dystansach tych poprawnych odcinków.
Odcinki mieszające paliwa nie wchodzą ani do spalania, ani do kosztu 100 km.
Nie należy odfiltrowywać innych paliw z listy przed wyznaczeniem odcinków,
bo ukryłoby to informację o mieszanym odcinku.

Do pomiaru potrzebne są co najmniej dwa pełne tankowania jednego paliwa,
rosnący dystans oraz komplet wpisów pomiędzy nimi. Metoda zakłada podobny poziom
napełnienia baku przy obu pełnych tankowaniach. Nie odtwarza pominiętych lub usuniętych zakupów.

### API i przykłady

| API | Wynik / jednostka |
| --- | --- |
| `FuelStatistics.refuelingCostGrosz(record)` | `BigInt`, koszt jednego tankowania w gr |
| `FuelStatistics(records).totals` | Liczba wpisów, suma ml, wydatki gr, ważona cena gr/l |
| `monthlyTotals(year: ..., month: ...)` | Takie same sumy dla wybranego miesiąca i roku |
| `intervals` / `usableIntervals` | Wszystkie zamknięte / poprawne odcinki |
| `averageConsumptionLitersPer100Km` | Dokładny ułamek l/100 km lub `null` |
| `estimatedCostGroszPer100Km` | Dokładny ułamek szacunkowych gr/100 km lub `null` |

Przykłady kontrolowane, obecne wyłącznie w testach:

| Dane | Oczekiwany wynik |
| --- | --- |
| 42,501 l × 6,49 zł/l | Koszt **275,83 zł** |
| 0,001 l × 5,00 zł/l | Koszt **0,01 zł** po zaokrągleniu połowy grosza |
| 40 l po 6,00 zł + 10 l po 8,00 zł | Wydatki **320,00 zł**, ilość **50 l**, średnia cena **6,40 zł/l** |
| Pełne przy 10 000 km; częściowe 15 l po 6,00 zł; pełne 25 l po 7,00 zł przy 10 500 km | **8,00 l/100 km**, szacunkowo **53,00 zł/100 km**; początkowe paliwo wyłączone |
| Pełne przy 10 000 km; pełne 40 l po 6,00 zł przy 10 500 km; pełne 90 l po 7,00 zł przy 12 000 km | **6,50 l/100 km**, szacunkowo **43,50 zł/100 km**; łącznie 130 l / 2000 km |

Nowe testy nie otwierają SQLite i nie potrzebują emulatora. Obejmują koszty,
granice grosza, duże wartości, strefy i krańce zakresu dat, miesiące, ceny ważone,
pełne/częściowe tankowania, niepoprawne i mieszane odcinki, brak danych oraz
ponowne obliczenia po edycji i usunięciu. Uruchomienie samej logiki:

```powershell
flutter test test/logic/fuel_statistics_test.dart
```

Nie zmieniono schematu SQLite, bibliotek, formularza, pulpitu, historii ani statystyk UI.
## Etap 4B — wyniki w interfejsie

- Pulpit pokazuje wydatki bieżącego miesiąca i koszt ostatniego tankowania.
  Spalanie zawiera nazwę paliwa, jeżeli poprawne odcinki dotyczą jednego rodzaju.
  Przy kilku rodzajach zamiast wspólnego spalania jest `—` i wskazanie wyboru
  paliwa w Statystykach. Koszt 100 km ma symbol `≈` i wyjaśnienie szacunku.
- Formularz przelicza koszt podczas wpisywania litrów i ceny, również w edycji.
  Przecinek i kropka działają. Puste, niepełne, zerowe lub niepoprawne wartości
  dają `— zł`; poprawna kwota zaokrąglona do zera daje `0,00 zł`.
  `costGroszForUnits` jest wspólną implementacją kosztu dla podglądu i rekordów.
  Nie tworzymy zastępczego modelu ani nie zapisujemy kosztu do bazy.
- Mapper wpisu wyświetla ten sam koszt w historii, ostatnim tankowaniu i szczegółach.
  Zmiana ilości lub ceny po edycji odświeża wszystkie te widoki.
- Statystyki ogólne pokazują wydatki, ilość z dokładnością do 0,001 l, liczbę
  tankowań oraz średnią cenę ważoną ilością. Średnia cena jest zaokrąglana do groszy/l.
- Wybór miesiąca i roku od razu zmienia wydatki, liczbę tankowań i ilość paliwa.
  Miesiąc bez wpisów daje rzeczywiste zerowe sumy oraz komunikat o braku tankowań.
- W sekcji „Spalanie i koszty” jest wybór Benzyna / Diesel / LPG. Dotyczy tylko
  pomiaru spalania i kosztu 100 km; ogólne i miesięczne zakupy obejmują wszystkie paliwa.
  Domyślne paliwo pochodzi z jedynego poprawnego pomiaru lub najnowszego wpisu.
  Ręczny wybór pozostaje zachowany podczas przełączania zakładek i operacji CRUD.
- `measurementForFuel` filtruje **poprawne odcinki z całej historii**, a nie same
  rekordy wybranego paliwa. Dzięki temu inne tankowania nadal wykluczają odcinki
  mieszane. Wspólna agregacja zachowuje dokładnie wzory etapu 4A: sumy litrów,
  kosztów i dystansów. Brak poprawnych odcinków wybranego paliwa daje `—` i opis.
- `RefuelingController` tworzy `FuelStatistics` raz po odczycie albo udanej zmianie
  listy. Miesiące i podsumowania paliw są buforowane w obrębie tej migawki.
  Zmiana miesiąca, paliwa, zakładki i otwieranie szczegółów nie odczytują ponownie bazy.
- `PolishNumbers` formatuje wartości z `BigInt` i `ExactRatio`, bez konwersji do
  `double`: przecinek dziesiętny, spacje tysięcy i zawsze dwie cyfry kwot PLN.
- Błąd odczytu SQLite nadal pokazuje ekran ponowienia odczytu, a nie fałszywy
  pusty dziennik lub zerowe statystyki. Nie zmieniono schematu, walidacji ani zależności.

### Testowanie etapu 4B

`test/statistics_integration_test.dart` obejmuje formatowanie, koszt formularza,
rzeczywiste rekordy na pulpicie i w szczegółach, ogólne i miesięczne statystyki,
pełne/częściowe tankowania, wybór paliwa, brak danych, CRUD, trwałość bazy plikowej
oraz duży tekst przy rozmiarach 320×480, 640×320 i 1024×800.
Bazy działają w pamięci lub w osobnych katalogach tymczasowych.

Test Androida `integration_test/statistics_flow_test.dart` korzysta z osobnego
pakietu `.integration` i pliku `fueltrack_test_4b_<RUN>.db`. Przed otwarciem pliku
sprawdza wariant i identyfikator przebiegu. Parametr `--no-uninstall` zachowuje
dane aplikacji testowej pomiędzy procesami; zwykła aplikacja jest oddzielna.

```powershell
$testRun = Get-Date -Format yyyyMMddHHmmss
flutter test integration_test/statistics_flow_test.dart -d emulator-5554 --flavor integration --no-uninstall --dart-define=FUELTRACK_TEST_PHASE=create --dart-define=FUELTRACK_TEST_RUN=$testRun
flutter test integration_test/statistics_flow_test.dart -d emulator-5554 --flavor integration --no-uninstall --dart-define=FUELTRACK_TEST_PHASE=verify --dart-define=FUELTRACK_TEST_RUN=$testRun
flutter test integration_test/statistics_flow_test.dart -d emulator-5554 --flavor integration --no-uninstall --dart-define=FUELTRACK_TEST_PHASE=deleted --dart-define=FUELTRACK_TEST_RUN=$testRun
```

`create`: kontrolowane wpisy LPG i benzyny wyłącznie w bazie testowej, następnie
formularz → zapis → pulpit → historia → szczegóły → edycja → statystyki,
wybór paliwa i miesiąca. `verify`: nowy proces potwierdza zapisaną edycję i wyniki,
usuwa wpis zamykający pomiar benzyny i sprawdza aktualizację. `deleted`: kolejny
proces potwierdza trwałość usunięcia i wyników, po czym usuwa tylko własny plik testowy.
Automatyczne wpisywanie używa kontrolowanego kanału tekstowego Fluttera; SQLite jest natywne.

Wszystkie trzy fazy 4B przeszły na Androidzie 17. Zweryfikowano m.in. podgląd
175,00 zł → 245,00 zł po edycji, ogólne wydatki 785,00 zł, średnią cenę 5,06 zł/l,
osobne spalanie benzyny 10,00 i LPG 6,00 l/100 km oraz zmianę wyników po usunięciu
pełnego tankowania. Kontrolne SHA-256 bazy zwykłej aplikacji jest identyczne jak przed testami.
Ponownie przeszło także pięć faz wcześniejszych scenariuszy Androida:
3B `create/verify` oraz 3C `create/verify/empty`. Łącznie uruchomiono osiem faz
integracyjnych, wyłącznie w osobnym pakiecie `.integration`; własne pliki baz
są usuwane po końcowej fazie odpowiedniego scenariusza.

### Samodzielne sprawdzenie

1. Uruchom zwykłe **FuelTrack**: `flutter run -d emulator-5554`.
2. Wpisz do formularza `42,501` l i `6,49` zł/l. Podgląd kosztu powinien wynieść
   **275,83 zł**. Sprawdź zmianę kwoty po zmianie pól i `— zł` po usunięciu ceny.
3. Zapisz własne tankowanie. Porównaj kwotę w ostatnim tankowaniu, historii i szczegółach.
4. W Statystykach sprawdź sumy, cenę ważoną i inny miesiąc, także bez wpisów.
5. Do testu spalania potrzebne są pełne tankowania tego samego paliwa z dodatnim
   dystansem i komplet wpisów pomiędzy nimi. Dla 40 l na 500 km oczekuj **8,00 l/100 km**;
   przy cenie tego uzupełnienia 6,00 zł/l koszt wyniesie szacunkowo **48,00 zł/100 km**.
   Paliwo z pierwszego pełnego tankowania jest wyłączone z pomiaru.
6. Edytuj litry lub cenę, potem usuń wybrany wpis po potwierdzeniu. Wszystkie ekrany
   powinny od razu pokazywać nowe wyniki. Sprawdź je również po zamknięciu i uruchomieniu aplikacji.
7. Przy różnych paliwach wybierz paliwo w Statystykach. Odcinki mieszane są pomijane;
   pulpit nie pokazuje wspólnego spalania dla nieporównywalnych rodzajów paliwa.

Nie odinstalowuj aplikacji ani nie czyść jej danych podczas sprawdzania trwałości.
Etapy 5A i 5B opisano poniżej. Kolejny etap wymaga osobnego potwierdzenia.

## Etap 5A — lokalizacja na żądanie

- Jedyną nową bezpośrednią zależnością jest `geolocator 14.1.2`.
  `GeolocatorLocationService` sprawdza usługi i uprawnienia dopiero po naciśnięciu
  „Pobierz lokalizację”. Nie wykonuje pomiarów przy otwieraniu ani edycji formularza.
- Odczyt oczekuje maksymalnie 20 sekund po sprawdzeniu uprawnień. Czas na odpowiedź
  użytkownika w systemowym oknie uprawnienia nie jest częścią tego limitu.
  Pierwsza pozycja kończy pomiar. Anulowanie, wyjście z formularza, zapis i przejście
  aplikacji do tła również kończą subskrypcję; spóźnione wyniki są ignorowane.
  Nie ma ciągłego śledzenia ani automatycznego wznowienia po powrocie.
- Serwis używa krótkiej, anulowalnej subskrypcji oficjalnego interfejsu wtyczki
  zamiast nieanulowalnego Future pojedynczego odczytu. Android używa systemowego
  `LocationManager` (`forceLocationManager: true`). Pozwala to również uniknąć
  blokującego okna konfiguracji Google Play Services zaobserwowanego na emulatorze.
- Android deklaruje tylko lokalizację przybliżoną i dokładną. Nie dodano uprawnień
  lokalizacji w tle ani usługi pierwszoplanowej z powiadomieniem. Użytkownik może
  wybrać lokalizację przybliżoną. Obsługiwane są odmowa, trwała odmowa, wyłączone
  usługi, limit czasu, stara pozycja i błąd odczytu, z polskimi komunikatami.
  Odpowiednie przyciski otwierają ustawienia aplikacji lub usług lokalizacji.
  Funkcje sprzętowe lokalizacji, GPS i lokalizacji sieciowej są jawnie opcjonalne
  (`uses-feature required="false"`), zgodnie z
  [dokumentacją manifestu Androida](https://developer.android.com/guide/topics/manifest/uses-feature-element).
- Formularz pokazuje współrzędne i szacowaną dokładność w metrach. Pomiar
  przybliżony, o nieznanej dokładności albo dokładności gorszej niż 100 m wymaga
  „Użyj tego pomiaru”. To próg ostrzegawczy aplikacji, nie gwarancja wskazania stacji.
  Pozycje starsze niż dwie minuty lub z datą ponad 30 sekund w przyszłości są odrzucane.
- Nowy pomiar nie zastępuje poprzednich współrzędnych po błędzie ani bez potwierdzenia
  słabej jakości. „Usuń lokalizację” usuwa ją z formularza; baza zmienia się dopiero
  po zapisaniu. Anulowanie edycji zachowuje zapisane dane.
- Można zapisać tankowanie bez GPS, także po odmowie lub w trakcie oczekiwania.
  Zapis w trakcie pomiaru anuluje go i używa dotychczas wybranych współrzędnych.
  Wielokrotne żądania są blokowane. Obsługa GPS jest wydzielona do serwisu,
  kontrolera `ChangeNotifier` i sekcji formularza; testy wstrzykują atrapę serwisu.
- Zapis korzysta z istniejących `latitude`/`longitude`; schemat SQLite nadal ma
  wersję 1. Dokładność i czas pomiaru są metadanymi bieżącego formularza, nie nowymi
  kolumnami. Po ponownym otwarciu wpisu dokładność jest oznaczona jako nieznana.
  Stary adres jest zachowywany przy zwykłej edycji, a usuwany po przyjęciu nowego
  pomiaru, aby nie opisywał innych współrzędnych.
- iOS otrzymał polski opis `NSLocationWhenInUseUsageDescription`; ustawienia
  Apple jawnie wyłączają pomiary w tle. Budowanie i weryfikacja iOS wymagają Maca.
  Nie dodano map, geokodowania, żądań adresu z internetu ani etapu 5B.

### Samodzielne sprawdzenie GPS na emulatorze

Do symulowanych pozycji najlepiej użyć osobnej aplikacji **FuelTrack Test**,
aby nie dodawać testowych tankowań do własnego dziennika:

```powershell
flutter run --flavor integration -d emulator-5554
```

1. W formularzu przewiń do „Lokalizacja stacji”. Bez naciśnięcia przycisku aplikacja
   nie powinna pytać o uprawnienie. Możesz normalnie zapisać wpis bez GPS.
2. W emulatorze otwórz **Extended controls → Location**, ustaw pozycję i wybierz
   **Send**. Alternatywnie wyślij punkt przez ADB (najpierw długość, potem szerokość):

   ```powershell
   adb -s emulator-5554 emu geo fix 21.0122 52.2297
   ```

3. Naciśnij „Pobierz lokalizację”, zaakceptuj uprawnienie **While using the app**
   lub **Only this time**. Jeśli pomiar czeka, wyślij punkt ponownie. Oczekuj okolic
   `52,229700`, `21,012200` oraz informacji o dokładności. Słaby/przybliżony pomiar
   zatwierdź osobnym przyciskiem. Zapisz tankowanie i otwórz szczegóły z historii.
4. Zamknij i ponownie uruchom aplikację. Współrzędne mają pozostać zapisane.
   Edycja notatki bez nowego pomiaru ma je zachować. Sprawdź ponowny pomiar,
   „Usuń lokalizację”, zapis oraz odrzucenie niezapisanej zmiany.
5. W ustawieniach uprawnień **FuelTrack Test** odmów dostępu, potem ponów żądanie
   w aplikacji. Przy trwałej odmowie powinien pojawić się przycisk ustawień aplikacji.
   Wybór **Approximate** powinien wymagać potwierdzenia pomiaru. Zmianę precyzji
   wykonuj po zapisaniu formularza: Android może wtedy zakończyć proces aplikacji.
6. Wyłącz systemową lokalizację, naciśnij przycisk pobierania i sprawdź komunikat
   oraz „Ustawienia lokalizacji”. Włącz usługi, wróć i ponów pomiar. Sprawdź też
   anulowanie pomiaru i wyjście z formularza. Po próbie przywróć usługi lokalizacji.

Nie odinstalowuj ani nie czyść danych zwykłej aplikacji **FuelTrack**.
Wariant `integration` ma inny identyfikator pakietu i własny katalog danych.

### Automatyczne testy GPS

`test/services/location_service_test.dart` sprawdza serwis i kontroler z atrapami,
a `test/location_form_test.dart` formularz, zapis do rzeczywistego SQLite FFI,
historię, szczegóły, błędy, zachowanie poprzedniej pozycji, anulowanie, cykl życia,
blokadę ponowień i układ z dużą czcionką. Nie wymagają GPS, sieci ani emulatora.

`integration_test/location_flow_test.dart` używa prawdziwej wtyczki i SQLite na
Androidzie. Wymaga `--flavor integration --no-uninstall` oraz liczbowego
`FUELTRACK_TEST_RUN` (10–20 cyfr). Przykład fazy tworzenia:

```powershell
flutter test integration_test/location_flow_test.dart -d emulator-5554 --flavor integration --no-uninstall --dart-define=FUELTRACK_GPS_CASE=create --dart-define=FUELTRACK_TEST_RUN=1793302057202
```

Scenariusze `create` i `verify` używają tego samego identyfikatora uruchomienia:
pierwszy zapisuje pozycję i edytuje notatkę, drugi w nowym procesie sprawdza trwałość,
także bez aktualnych uprawnień. Pozostałe scenariusze to `denied`, `forever`,
`disabled` i `approximate`. Uprawnienia i usługi trzeba odpowiednio ustawić przed
testem; `denied` wymaga odmowy w systemowym oknie, a `disabled` ponownego włączenia
usług po znaczniku `FUELTRACK_GPS_WAIT_ENABLE`. Dla pomiarów należy wysyłać punkt
emulatora w trakcie oczekiwania. Testy nie zmieniają uprawnień samodzielnie.

Pliki mają nazwy `fueltrack_test_5a_<RUN>_<CASE>.db`; po końcowej fazie test usuwa
tylko swój plik. `create` celowo zostawia go do `verify`. Test odmawia pracy w
pakiecie produkcyjnym, a Gradle blokuje kompilację testu z niewłaściwym wariantem.

Dokumentacja: [geolocator](https://pub.dev/packages/geolocator),
[uprawnienia Androida](https://developer.android.com/develop/sensors-and-location/location/permissions/runtime),
[symulowanie lokalizacji](https://developer.android.com/develop/sensors-and-location/location/testing).

## Etap 5B — adres, HTTP i działanie offline

### Wybór i ograniczenia dostawcy

29.10.2026 sprawdzono [publiczne zasady Nominatim](https://operations.osmfoundation.org/policies/nominatim/)
i [dokumentację reverse geocoding](https://nominatim.org/release-docs/latest/api/Reverse/).
Nominatim wymaga m.in. maksymalnie 1 żądania/s **łącznie dla wszystkich instalacji**,
identyfikacji aplikacji, atrybucji, cache oraz możliwości zmiany usługi bez aktualizacji.
Samo ograniczenie w telefonie nie zapewnia limitu całej aplikacji. Bez własnego
serwera koordynującego ruch publiczny Nominatim nie został włączony.

Wybrano publiczny serwer demonstracyjny **Photon od komoot**:
`https://photon.komoot.io/reverse`. Jego [warunki](https://github.com/komoot/photon#demo-server)
pozwalają na niewielki ruch projektowy, z możliwością ograniczenia lub blokady
nadmiernego użycia i bez gwarancji dostępności. To rozwiązanie do niewielkiej
demonstracji studenckiej. Przed szerszą dystrybucją należy uzgodnić usługę z odpowiednim
dostawcą albo uruchomić własny serwer Photon; nie zakładamy bezwarunkowej dostępności
publicznego serwera w produkcji.

- Żądania wykonuje wyłącznie przycisk **„Pobierz adres”**. Otwieranie formularza,
  edycja tekstu, zapis, historia i statystyki nie uruchamiają geokodowania.
- Wspólny dla instancji serwisu w jednym procesie limiter pozwala rozpocząć
  kolejne żądanie najwcześniej po 1,1 s. Nie jest to koordynacja całej floty;
  nie przedstawiamy tego mechanizmu jako spełnienia limitu publicznego Nominatim.
- Cache w RAM: do 64 adresów, 24 godziny ważności, usuwanie według LRU.
  Klucz obejmuje serwer i współrzędne do 6 miejsc dziesiętnych (około 0,1 m).
  Trafienie cache nie wykonuje HTTP. Restart czyści cache w RAM, zachowując
  wszystkie adresy zapisane w tankowaniach w SQLite.
- `User-Agent` identyfikuje `FuelTrack/0.1.0` oraz `pl.edu.fueltrack.fueltrack`.
  Przy formularzu i zapisanym adresie w szczegółach widoczna jest atrybucja
  **© OpenStreetMap contributors (ODbL)** z adresem
  `https://www.openstreetmap.org/copyright`, zgodnie z
  [wytycznymi OSMF](https://osmfoundation.org/wiki/Licence/Attribution_Guidelines).
- Dane są przybliżone. [API Photon](https://github.com/komoot/photon/blob/master/docs/api-v1.md)
  szuka jednego pobliskiego obiektu w promieniu 100 m; brak numeru budynku lub
  dokładnego adresu jest możliwy. Nie pobieramy ani nie uzupełniamy nazwy stacji.
  Korzystamy z domyślnego języka nazw OSM; nie wymuszamy nieobsługiwanego `lang=pl`.
  Interfejs i komunikaty aplikacji pozostają po polsku.

### Implementacja

- `GeocodingService` i adapter `PhotonProvider` oddzielają HTTP i format odpowiedzi
  od formularza. Można wstrzyknąć klienta HTTP, ustawienia, limiter, zegar i cache.
  Dodano wyłącznie bezpośrednią zależność `http 1.6.0` (wcześniej pośrednią).
- Limit 10 sekund obejmuje oczekiwanie na odpowiedź i pobieranie jej treści.
  Żądania są anulowalne, a klient zamykany po wyniku, błędzie, anulowaniu lub timeout.
  Nie podążamy za przekierowaniami. Treść JSON ma limit 64 KiB, a adres z API
  500 znaków. Komunikaty rozróżniają sieć, timeout, 4xx, 429, 5xx, błędny JSON
  oraz brak użytecznego adresu. Dla 429 respektujemy `Retry-After` w sekundach
  lub jako datę HTTP; bez poprawnego nagłówka odczekujemy co najmniej minutę.
  Nie ma automatycznych ponowień ani zapytań masowych.
- Pole **„Adres (opcjonalnie)”** umożliwia ręczny wpis, poprawkę i usunięcie adresu,
  także bez GPS. Samo pobranie adresu wymaga już wybranych współrzędnych.
  Wskaźnik ładowania i przycisk anulowania dotyczą tylko adresu; można dalej
  edytować formularz lub zapisać tankowanie bez czekania na serwer.
- Błąd API nie usuwa poprzedniego adresu ani współrzędnych. Przyjęcie nowego
  pomiaru GPS usuwa poprzedni adres. Ręczna edycja, zmiana współrzędnych, usunięcie
  lokalizacji, zapis, wyjście z formularza i przejście do tła unieważniają
  wcześniejsze żądanie. Spóźniona odpowiedź nie nadpisuje nowych danych.
- **„Ustawienia adresu”** pozwalają wyłączyć HTTP lub zmienić pełny endpoint HTTPS
  na inny serwer zgodny z formatem Photon i danymi OSM, bez aktualizacji aplikacji.
  Obsługa zupełnie innego formatu API wymaga nowego adaptera. Nie jest to zdalne
  przełączanie wszystkich instalacji przez operatora. Publiczny Nominatim jest
  celowo odrzucany w tym ustawieniu. URL nie może zawierać loginu, parametrów ani
  fragmentu. Przed wybraniem innego serwera trzeba sprawdzić jego zasady użycia.
- Ustawienia zapisujemy w małym pliku `fueltrack_geocoding.json` w katalogu danych
  aplikacji. Błędny plik zatrzymuje HTTP i pozwala poprawić ustawienia; nie następuje
  cichy powrót do innego dostawcy. Zapis używa pliku tymczasowego i podmiany.
- Istniejące `latitude`, `longitude` i `location_address` przechowują wynik razem
  z tankowaniem. Schemat SQLite nadal ma wersję 1. Adres jest dostępny offline
  po ponownym uruchomieniu. Dodawanie, historia, edycja, usuwanie, koszty i spalanie
  nie zależą od powodzenia HTTP. Uprawnienie `INTERNET` dodano także do głównego
  manifestu, aby sieć działała poza wariantem debug.

### Samodzielne sprawdzenie API i braku internetu

Do prób z przykładowymi pozycjami użyj osobnej aplikacji **FuelTrack Test**:

```powershell
flutter run --flavor integration -d emulator-5554
```

1. Wypełnij formularz. Wpisz adres ręcznie bez GPS i zapisz wpis. Sprawdź go
   w historii i szczegółach — żądanie sieciowe nie powinno być potrzebne.
2. W nowym formularzu pobierz GPS, wysyłając punkt z **Extended controls → Location**
   emulatora (np. szerokość `52.2297`, długość `21.0122`, **Send** podczas odczytu).
   Samo pobranie GPS nie pobiera adresu. Naciśnij **„Pobierz adres”** i obserwuj
   ładowanie. Sprawdź adres, popraw go, zapisz i otwórz szczegóły.
3. Ponowne pobranie dla tego samego punktu korzysta z cache i pokazuje odpowiedni
   komunikat. Nie generuj serii zapytań do publicznego API w celu wywołania 429.
4. Po zapisaniu zamknij i uruchom aplikację ponownie (czyści tylko cache w RAM).
   Wyłącz Wi-Fi i transmisję danych emulatora, otwórz edycję zapisanego wpisu
   i naciśnij „Pobierz adres”. Oczekuj komunikatu o połączeniu, z zachowanym starym
   adresem i GPS. Zmień notatkę i zapisz; sprawdź też historię i statystyki offline.
   Potem przywróć połączenie. Jeśli wynik nadal jest w cache, pobranie może działać
   bez sieci — to prawidłowe zachowanie.
5. Sprawdź „Usuń adres” (GPS zostaje) i „Usuń lokalizację” (usuwa oba pola).
   Nowy pomiar GPS ma usunąć stary adres. Podczas HTTP spróbuj wpisać własny adres,
   anulować operację, zapisać wpis lub wrócić z formularza.
6. W „Ustawieniach adresu” wyłącz pobieranie online. Zapisz ustawienia, zamknij
   aplikację i ponownie je otwórz: wybór ma zostać zachowany. Zmieniaj serwer tylko
   na usługę zgodną z Photon, której użycie jest dozwolone.

Nie odinstalowuj zwykłego FuelTrack ani nie czyść jego danych.
Kolejny etap nie został rozpoczęty.

### Testy i kontrolowana próba sieci

Zwykłe testy korzystają wyłącznie z atrap HTTP i kontrolowanych JSON. Obejmują
serwis, błędy, nagłówki, cache/limity, przerwanie odpowiedzi, ręczną edycję,
zapis do SQLite, nawigację, anulowanie, spóźnione odpowiedzi i dużą czcionkę.

Test Androida ma fazy `create`, `verify` i `offline`:

```powershell
flutter test integration_test/geocoding_flow_test.dart -d emulator-5554 --flavor integration --no-uninstall --dart-define=FUELTRACK_TEST_PHASE=create --dart-define=FUELTRACK_TEST_RUN=1793302057400
```

Powtórz polecenie z `verify`, używając tego samego numeru uruchomienia, aby sprawdzić
zimny restart i adres zapisany w SQLite. `create`/`verify` używają atrap HTTP.
Faza `offline` używa prawdziwego klienta dla zarezerwowanej domeny `.invalid`,
przy wyłączonej sieci emulatora: sprawdza błąd transportu i lokalny zapis, odczyt,
edycję, usuwanie oraz statystyki. Nie odpytuje publicznego API.
Po teście trzeba przywrócić poprzedni stan sieci.

Po integracji 5B ponownie przeszły także wszystkie sześć faz GPS (w tym odmowy,
wyłączone usługi i lokalizacja przybliżona) oraz osiem faz wcześniejszego CRUD
i statystyk. Razem z trzema fazami adresów daje to **17 udanych faz Androida 17**.
Wygląd nowej sekcji i ustawień oceniono również w zwykłym APK, otwierając pusty
formularz i zamykając go bez zapisu oraz bez wywoływania HTTP.

Wszystkie fazy wymagają osobnego pakietu `.integration` i izolowanych plików
`fueltrack_test_5b_<RUN>_<CASE>.db` oraz ich plików ustawień. Po końcowej fazie
usuwają tylko własne pliki; zwykła baza `fueltrack.db` pozostaje nietknięta.

Ręczny test prawdziwej usługi jest osobnym narzędziem, poza zestawem testów:

```powershell
dart run tool/check_geocoding.dart --live-check
```

Każde świadome uruchomienie wysyła jedno zapytanie dla publicznego punktu
w centrum Warszawy, nie lokalizacji telefonu. 29.10.2026 próba wykazała HTTP 400
przy wymuszonym `lang=pl`; po usunięciu tego parametru pojedyncza próba zwróciła
**„Rondo Romana Dmowskiego, 00-510 Warszawa, Polska”**. Łącznie wykonano dwie
pojedyncze próby diagnostyczne, oddzielone poprawką kodu. Nie ma automatycznych
wywołań tego narzędzia ani wbudowanego ponawiania.

## Etap 6 — pamięć, bateria i stabilność

### Oszczędzanie pamięci

Historia używa jednego leniwego `SliverList.builder` dla nagłówków i kart.
Sformatowane opisy powstają tylko dla budowanych kart; nie ma dodatkowej listy
tekstowych kopii wszystkich tankowań. Metadane miesięcy odświeżają się po zmianie
migawki rekordów. Statystyki i wyniki filtrów współdzielą migawkę danych, zamiast
przeliczać się przy każdym przełączeniu zakładki. Kontrolery formularza są zwalniane,
a spóźnione odpowiedzi nie odtwarzają zamkniętego lub nieaktualnego stanu.

W kontrolowanej próbie **Android profile, 5000 wpisów** liczba zbudowanych kart
spadła ze 170 do 6, a sterta Dart po GC z 32,264 do 17,434 MiB. RSS procesu
wynosił 332,531/300,617 MiB. Nie jest to gwarancja zużycia RAM na każdym telefonie.
Pełne próbki przed/po dla 100/1000/5000 rekordów, pomiary klatek i ograniczenia
DevTools opisano w [raporcie etapu 6](docs/stage6-report.md).

### Baza i zasoby

Właściciel dziennika współdzieli połączenie `AppDatabase`, które zamyka przy
zwalnianiu. Równoczesne odczyty inicjalizujące korzystają z jednego Future.
Odczyt posortowanej historii wykorzystuje istniejący `idx_refuelings_date`;
test `EXPLAIN QUERY PLAN` potwierdza brak tymczasowego sortowania.
CRUD aktualizuje migawkę w RAM, bez kolejnego pełnego odczytu. Schemat pozostał
bez zmian. Wszystkie modele nadal są w RAM — nie dodano paginacji dla ogromnych
dzienników ani nie zmieniono algorytmów obliczeniowych.

### GPS, cache API i bateria

GPS uruchamia tylko przycisk użytkownika. Subskrypcja kończy się po pozycji,
błędzie, anulowaniu lub limicie oczekiwania na pomiar (20 s). Nie ma śledzenia
w tle ani cyklicznego odpytywania. Serwis HTTP zamyka klienta i jawnie odłącza
strumień odpowiedzi również po timeout/anulowaniu. Cache adresów ma limit 64
wpisów i ważność 24 h; trafienie nie generuje HTTP. Limiter procesu (1,1 s)
i `Retry-After` ograniczają ponowienia, bez automatycznego odpytywania.
To zmniejsza liczbę odczytów GPS i transmisji; nie wykonano pomiaru zużycia baterii
w procentach ani nie deklarujemy takiego wyniku.

### Offline i testowanie

Dodawanie, edycja, usuwanie, historia i statystyki działają bez internetu.
Pobranie adresu jest opcjonalne; błąd sieci nie blokuje zapisu. Dane i adresy
zapisane w SQLite przetrwają restart, a cache w RAM jest wtedy tworzony od nowa.
Testy HTTP używają atrap, a próba natywnego transportu offline z wyłączonym
Wi-Fi i danymi kieruje się do zarezerwowanej domeny `.invalid`.
W etapie 6 nie odpytywano publicznego serwera Photon.

Nowe testy obejmują zasoby i asynchronię, szybkie kliknięcia tras/dialogów,
duże czcionki, małe i obrócone ekrany, długie teksty, klawiaturę, grupowanie
miesięcy z różnymi strefami oraz wydajność. Testy Androida używają wyłącznie
`--flavor integration`, osobnego pakietu i baz. Nie wolno czyścić ani odinstalowywać
zwykłej aplikacji do testów. Surowe pomiary są w `docs/performance/`;
instrukcja odtworzenia i ręcznej kontroli jest w [raporcie](docs/stage6-report.md).
Etap 7 nie został rozpoczęty.

## Etap 7 — konta FuelTrack

FuelTrack korzysta z Firebase Authentication do rejestracji, logowania i resetu
hasła przez e-mail. Po uruchomieniu `authStateChanges()` przywraca stan sesji.
Po zalogowaniu ikona „Moje konto” w górnym pasku otwiera adres e-mail i przycisk
„Wyloguj się”. Reset ma neutralne potwierdzenie, a e-mail resetujący jest
zamawiany z językiem polskim. Hasłem i sesją zarządza Firebase SDK.

### Konfiguracja Firebase na Androidzie

W projekcie **`dziennik-tankowania`** włączono **Authentication → Sign-in method →
Email/Password**. Wariant `production` używa pakietu `pl.edu.fueltrack.fueltrack`.
Wtyczka Google Services przetwarza `android/app/src/production/google-services.json`
na zasoby Androida. `Firebase.initializeApp()` odczytuje te zasoby, a
`authStateChanges()` przekazuje bieżącą sesję do aplikacji. Opcje wygenerowane
przez FlutterFire w `lib/firebase_options.dart` są zgodne z konfiguracją Androida.
Plik Dart jest pomocniczy, ponieważ źródłem opcji w tym wariancie są zasoby Gradle.
[Konfiguracja Google Services dla Androida](https://firebase.google.com/docs/android/google-services-plugin-and-file)

Repozytorium zawiera `google-services.json` wariantu `production` z publicznymi
identyfikatorami klienta. Lokalne opcje Dart, metadane CLI i klucze kont
usługowych pozostają poza Gitem. [Klucze API Firebase](https://firebase.google.com/docs/projects/api-keys)

Uruchom aplikację z katalogu repozytorium.

```powershell
flutter pub get
flutter run --flavor production -d emulator-5554
```

Poniższe polecenia służą do odtworzenia konfiguracji istniejącego projektu,
jeśli zmieni się konfiguracja klienta. Wymagają Firebase CLI na `PATH` i konta
Google z dostępem do projektu. [Firebase CLI dla Windows](https://firebase.google.com/docs/cli#windows)

```powershell
firebase login
firebase projects:list
dart pub global activate flutterfire_cli
dart pub global run flutterfire_cli:flutterfire configure --yes --project=dziennik-tankowania --platforms=android --android-package-name=pl.edu.fueltrack.fueltrack --android-out=android/app/src/production/google-services.json --out=lib/firebase_options.dart
```

FlutterFire dopasowuje rejestrację Androida po identyfikatorze pakietu.
[Konfiguracja FlutterFire](https://firebase.google.com/docs/flutter/setup)
· [konfiguracja wariantów](https://github.com/invertase/flutterfire_cli#multi-build-configuration-setup)

Wariant `integration` ma pakiet `pl.edu.fueltrack.fueltrack.integration`,
własny katalog danych i lokalny Firebase Auth Emulator na potrzeby testów.
Zwykły start tego wariantu pokazuje informację o konfiguracji, jeśli brakuje
jego pliku JSON. Do ręcznego testu w chmurze można użyć osobnego projektu
testowego z Email/Password i zapisać jego plik tylko w `src/integration`.

```powershell
$fueltrackFirebaseTestProject = 'WPISZ_ID_ODREBNEGO_PROJEKTU_TESTOWEGO'
dart pub global run flutterfire_cli:flutterfire configure --yes --project=$fueltrackFirebaseTestProject --platforms=android --android-package-name=pl.edu.fueltrack.fueltrack.integration --android-out=android/app/src/integration/google-services.json --out=.dart_tool/firebase_options_integration.dart
flutter run --flavor integration -d emulator-5554
```

Aplikację iOS trzeba osobno skonfigurować i zweryfikować na macOS.

### Dane lokalne, import i offline

- Dziennik konta ma osobny plik `fueltrack_account_<SHA-256>.db`. Skrót obejmuje
  parę projektu Firebase i UID, więc zmiana e-maila nie zmienia pliku. Pulpit,
  historia i statystyki korzystają z połączenia bieżącego konta. Przy zmianie
  sesji usuwane są również otwarte trasy i pamięć adresów tej sesji. Zapis,
  który już dotarł do SQLite, może się zakończyć przed zamknięciem połączenia.
- Wylogowanie zachowuje plik konta. Oryginalny `fueltrack.db` sprzed logowania
  pozostaje osobno i nie jest przypisywany automatycznie. Tankowania są lokalne,
  a aplikacja nie synchronizuje ich między urządzeniami. Firebase Authentication
  kontroluje dostęp w interfejsie. Plik SQLite nie jest szyfrowany przez logowanie.
- Import pozostaje projektem. Wymaga wyboru konta i potwierdzenia po pokazaniu liczby
  wpisów ze źródła otwartego do odczytu. Proponowany mechanizm rezerwuje import
  dla wskazanego projektu i UID, kopiuje dane i zapisuje znacznik zakończenia
  w jednej transakcji bazy konta, a następnie sprawdza wynik i pokazuje liczbę
  przeniesionych wpisów. Identyfikator importu pozwala wznowić tę samą operację
  bez duplikatów po awarii. Oryginał służy jako zachowana kopia. Ten mechanizm
  wymaga decyzji, do którego konta mają trafić stare wpisy, oraz osobnej próby
  na kopii danych.
- Pierwsza rejestracja, logowanie i reset wymagają połączenia z Firebase. Gdy
  SDK przywróci lokalnie zapamiętaną sesję, SQLite i statystyki działają również
  po ponownym uruchomieniu offline. Cofnięcie dostępu na serwerze może zostać
  wykryte dopiero po połączeniu i sprawdzeniu sesji przez SDK. GPS i Photon
  pozostają odrębnymi operacjami. Adres bez trafienia w cache wymaga sieci.
  [Trwałość sesji Firebase Auth](https://firebase.google.com/docs/auth/flutter/start#persisting_authentication_state)

### Ręczne i automatyczne sprawdzenie kont

1. Użyj istniejącego konta A albo utwórz konto z adresem, do którego masz
   dostęp. Dodaj przykładowy wpis oznaczony „TEST A” i uruchom aplikację ponownie.
   Sprawdź adres w „Moje konto” i wpis w Historii.
2. Włącz tryb samolotowy i upewnij się, że Wi-Fi oraz dane są wyłączone. Zamknij i
   uruchom ponownie aplikację z zachowaną sesją. Dodaj lub edytuj wpis oraz
   sprawdź statystyki. Przywróć sieć.
3. W „Moje konto” wybierz „Wyloguj się”. Wpisz poprawny e-mail konta A i celowo
   błędne hasło. Sprawdź komunikat, a następnie zaloguj się poprawnymi danymi.
4. Wyloguj się i zaloguj na konto B. Sprawdź brak „TEST A”, dodaj „TEST B”
   i wróć na konto A. Sprawdź obecność „TEST A” i brak „TEST B” w Historii A.
5. Aby potwierdzić dostarczenie e-maila w projekcie `dziennik-tankowania`,
   wyloguj się, wybierz „Nie pamiętasz hasła?” i wpisz adres konta A. Otwórz
   otrzymaną wiadomość, w razie potrzeby sprawdź spam. Ustaw nowe hasło z linku,
   zaloguj się nim i sprawdź, czy dziennik A jest nadal dostępny.

`flutter test --no-pub` uruchamia testy widgetów z atrapą serwisu oraz izolowanym
SQLite. Na Androidzie osobny test używa rzeczywistego SDK i lokalnego
[Firebase Authentication Emulator](https://firebase.google.com/docs/emulator-suite/connect_auth).
W pierwszym terminalu uruchom emulator Auth.

```powershell
firebase emulators:start --only auth --project demo-fueltrack-stage7 --config tool/auth-emulator.json
```

W drugim terminalu uruchom trzy fazy w podanej kolejności. Pomiędzy nimi wymuś
zatrzymanie wyłącznie pakietu `pl.edu.fueltrack.fueltrack.integration`. Przed
fazą `offline` włącz tryb samolotowy oraz wyłącz Wi-Fi i dane na emulatorze.
Przywróć połączenie przed `verify`. Użyj tego samego numeru we wszystkich fazach.

```powershell
$fueltrackRun = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
$fueltrackPhase = 'create'  # następnie 'offline' i 'verify'
adb -s emulator-5554 shell am force-stop pl.edu.fueltrack.fueltrack.integration
flutter test integration_test/auth_flow_test.dart --no-pub --no-uninstall --flavor integration -d emulator-5554 "--dart-define=FUELTRACK_TEST_RUN=$fueltrackRun" "--dart-define=FUELTRACK_TEST_PHASE=$fueltrackPhase"
```

Konta projektu demo są tworzone w pamięci lokalnego emulatora. Port 19099 jest
nasłuchiwany na hoście na `127.0.0.1`, a dostęp HTTP z Androida do `10.0.2.2`
jest dozwolony wyłącznie w wariancie `integrationDebug`. Test fazy `verify`
sprząta swoje pliki po nazwach z numerem przebiegu. Zwykła baza FuelTrack jest
poza zasięgiem tych testów.

### Wyniki weryfikacji etapu 7

Końcowe formatowanie objęło 84 lokalne pliki Dart, w tym wygenerowane opcje
Firebase. Analiza zakończyła się bez problemów, a wszystkie 272 testy
jednostkowe i widgetowe przeszły. Test przełączenia konta sprawdza także, że
połączenie SQLite poprzedniego konta jest zamknięte po załadowaniu nowego.

Na Androidzie 17 (API 37) przeszło 11 faz integracyjnych. Trzy fazy Firebase
Auth Emulator obejmują rejestrację, logowanie, odrzucenie złego hasła, reset,
wylogowanie, przełączanie A/B oraz odczyt i zapis po zimnym starcie offline.
Trzy fazy statystyk potwierdziły koszty i spalanie po zapisie, restarcie i
usunięciu wpisu. Trzy fazy geokodowania sprawdziły zapis i ponowny odczyt
adresu z kontrolowanej odpowiedzi HTTP oraz zapis tankowania przy braku sieci.
Dwie fazy GPS potwierdziły odczyt pozycji i zachowanie jej po restarcie.

Zbudowano oba APK debug. Sprawdzenie zasobów APK potwierdziło projekt
`dziennik-tankowania` wyłącznie w `production` oraz ustawienia HTTP lokalnego
emulatora wyłącznie w `integrationDebug`. Właściciel projektu potwierdził ekran
logowania i rejestrację w `production`. Po aktualizacji tego samego pakietu
przez `adb install -r` zimny start przywrócił sesję i otworzył ekran konta.
Zimny start w trybie samolotowym, przy wyłączonych Wi-Fi i danych, umożliwił
odczyt Historii i Statystyk. Suma SHA-256 oryginalnego `fueltrack.db` była
identyczna przed i po próbach.

Emulator Auth wygenerował kod resetu dla fikcyjnego konta. Dostarczenie
wiadomości w prawdziwym projekcie i użycie linku można sprawdzić ręcznie na
własnej skrzynce zgodnie z instrukcją powyżej. Flutter zgłasza ostrzeżenie
o Kotlin Gradle Plugin używanym przez wtyczki Firebase. Obie kompilacje przeszły
w obecnej konfiguracji narzędzi.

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

Bezpośrednie zależności aplikacji: Flutter i `flutter_localizations` z SDK,
`sqflite 2.4.5`, `path 1.9.1`, `geolocator 14.1.2`, `http 1.6.0`,
`firebase_core 5.1.0`, `firebase_auth 7.0.1` oraz `crypto 3.0.8`.
Zależności programistyczne: `flutter_test`, `flutter_lints`, `sqflite_common_ffi 2.4.5`
oraz `integration_test` z Flutter SDK.
`intl` jest zależnością pośrednią lokalizacji. Przechowujemy `pubspec.lock`
w Git dla powtarzalności instalacji.

## Struktura

```text
lib/
  main.dart                    # punkt wejścia
  app.dart                     # konfiguracja aplikacji i języka
  models/fuel_type.dart        # stabilne identyfikatory paliw
  models/refueling.dart        # typowany model i mapowanie pól
  data/app_database.dart       # połączenie, schemat i migracje SQLite
  data/refueling_repository.dart # pełne CRUD w SQLite
  data/geocoding_settings_store.dart # trwałe ustawienia usługi, bez migracji SQLite
  logic/refueling_input.dart   # walidacja i dokładna konwersja wejścia
  logic/refueling_validation.dart # chronologia przebiegu i błędy domenowe
  logic/exact_ratio.dart       # dokładne ułamki i zaokrąglanie połowy w górę
  logic/fuel_statistics.dart   # koszty, ceny ważone i odcinki między pełnymi
  services/location_service.dart # jednorazowa, anulowalna lokalizacja i uprawnienia
  services/geocoding_service.dart # HTTPS, Photon, błędy, cache i ograniczanie zapytań
  services/geocoding_settings.dart # konfiguracja serwera i kontrakt jej zapisu
  ui/
    controllers/refueling_controller.dart # współdzielony stan CRUD
    controllers/location_controller.dart # stan pomiaru i opcjonalna pozycja formularza
    screens/home_shell.dart    # zakładki i otwieranie widoku dodawania
    screens/dashboard_screen.dart # pulpit i ostatni zapisany wpis
    screens/refueling_form_screen.dart # formularz dodawania i edycji
    screens/history_screen.dart # historia, grupy miesięcy i stan pusty
    screens/refueling_details_screen.dart # szczegóły wpisu
    screens/statistics_screen.dart # statystyki bez danych i wybór miesiąca
    view_data/refueling_view_data.dart # dane prezentacyjne wpisu
    view_data/refueling_view_mapper.dart # model → teksty wyświetlane w ekranach
    view_data/statistics_presentation.dart # polskie kwoty i opisy dostępności pomiaru
    forms/refueling_form_values.dart # początkowe wartości interfejsu
    forms/decimal_input_formatter.dart # polski separator dziesiętny
    widgets/page_heading.dart # wspólny nagłówek ekranów
    widgets/refueling_history_card.dart # karta tankowania w historii
    widgets/month_picker_dialog.dart # wybór miesiąca i roku
    widgets/summary_metric_card.dart # karta wskaźnika lub pustej wartości
    widgets/refueling_form_section.dart # sekcje i układ pól
    widgets/refueling_number_field.dart # pole numeryczne
    widgets/form_picker_button.dart # wybór daty lub godziny
    widgets/refueling_form_previews.dart # podgląd kosztu
    widgets/refueling_location_section.dart # współrzędne, dokładność i działania GPS
    widgets/geocoding_settings_dialog.dart # zmiana serwera Photon i wyłączenie HTTP
    widgets/geocoding_attribution.dart # źródło danych OSM i licencja
    theme/app_theme.dart       # motyw Material Design 3
test/
  app_test.dart                # testy interfejsu
  refueling_form_test.dart     # kontrolki i tryb edycji formularza
  location_form_test.dart      # GPS, formularz, zapis SQLite i historia z atrapą GPS
  geocoding_form_test.dart     # adres, ładowanie, błędy HTTP, ręczna edycja i SQLite
  services/geocoding_service_test.dart # HTTP, parser, limit, cache i spójność lokalizacji
  services/location_service_test.dart # uprawnienia, anulowanie, błędy i jakość pomiaru
  decimal_input_formatter_test.dart # separator dziesiętny
  history_statistics_test.dart # historia, szczegóły, statystyki i nawigacja
  fixtures/refueling_entries.dart # wpisy wyłącznie do testów
  fixtures/refueling_records.dart # modele wyłącznie do testów SQLite
  models/refueling_test.dart   # model, jednostki i współrzędne
  data/app_database_test.dart  # rzeczywiste ograniczenia i wersja SQLite
  data/refueling_repository_test.dart # CRUD i trwałość pliku
  logic/refueling_input_test.dart # przecinek, precyzja i zakres wartości
  logic/refueling_crud_test.dart # chronologia, zachowanie ID/GPS i trwałość CRUD
  logic/fuel_statistics_test.dart # czysta logika kosztów i pomiaru spalania
  refueling_flow_test.dart     # pełny przepływ i błędy SQLite w interfejsie
  refueling_crud_flow_test.dart # edycja, usuwanie, potwierdzenia i błędy
  statistics_integration_test.dart # wyniki, formularz, miesiące/paliwa i CRUD na testowym SQLite
  resource_stability_test.dart # spóźnione odczyty, dispose, współdzielenie operacji i HTTP
  navigation_stability_test.dart # szybkie otwieranie ekranów i dialogów
  ui_stability_test.dart       # układy, długie teksty, strefy dat i klawiatura
  performance_test.dart        # SQL, migawka statystyk i leniwa historia 100/1000/5000
  support/app_test_harness.dart # izolowana baza dla testów ekranów
  support/fake_location_service.dart # kontrolowana atrapa serwisu GPS
  support/fake_geocoding_service.dart # kontrolowany serwis i JSON adresów
  support/performance_records.dart # kontrolowane dane tylko do pomiarów
integration_test/
  performance_test.dart        # Android profile, klatki, pamięć, formularze i obrót
  support/memory_probe.dart    # lokalne RPC VM Service, wyłącznie instrumentacja testowa
  refueling_flow_test.dart     # zapis i zimny restart na Androidzie
  refueling_crud_test.dart     # pełny CRUD i dwa zimne restarty w osobnym pakiecie
  statistics_flow_test.dart    # statystyki i pełny przepływ w osobnym pakiecie
  location_flow_test.dart      # rzeczywiste GPS, uprawnienia i restart w osobnym pakiecie
  geocoding_flow_test.dart     # adresy, SQLite, restart i brak sieci w osobnym pakiecie
tool/check_geocoding.dart      # ręczna próba jednego rzeczywistego zapytania HTTPS
android/                       # projekt Androida
ios/                           # projekt iOS na przyszłość
```

Sterownik pomiaru `test_driver/performance_driver.dart` zapisuje wyniki do
`.dart_tool/`; zapisane próbki porównawcze są w `docs/performance/`.
Pozostałe katalogi będą dodawane wraz z funkcjonalnościami.
Tymczasowy identyfikator aplikacji: `pl.edu.fueltrack.fueltrack`.

## Weryfikacja

W PowerShell, w katalogu projektu:

```powershell
flutter --version
flutter doctor -v
flutter pub get
dart format --output=none --set-exit-if-changed lib test integration_test test_driver tool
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
| Formatowanie | 75 plików Dart (w tym instrumentacja pomiarów), poprawne |
| `flutter analyze --no-pub` | Brak problemów |
| `flutter test --no-pub` | 265 testów przeszło: dotychczasowe 235 oraz 30 nowych testów etapu 6 |
| Geokodowanie Android 17 | Etap 6: ponownie przeszły create / verify (atrapa HTTP i natywne SQLite) oraz offline (rzeczywisty transport, potwierdzone Wi-Fi=0 i dane=0) |
| Kontrolowana próba HTTPS Photon | Wykonana w etapie 5B; etap 6 nie wysyłał żądań do publicznego Photon |
| GPS Android 17 | Etap 6: ponownie przeszły create / verify / denied / forever / disabled / approximate w osobnym pakiecie i bazach |
| Regresja Android 17: etapy 3B, 3C i 4B | Etap 6: ponownie przeszło osiem faz zapisu, CRUD, statystyk i zimnych restartów; łącznie z HTTP i GPS 17/17 faz |
| Pomiary etapu 6 | Host i Android profile przed/po dla 100/1000/5000 wpisów, klatki, RAM, 30 cykli formularza i obrót; surowe wyniki w `docs/performance/` |
| `flutter build apk --debug --no-pub` | Etap 6: zwykłe APK `production` zbudowane poprawnie, sprawdzone INTERNET, uprawnienia GPS i brak uprawnień w tle |
| Urządzenia Android | Emulator Android 17 (API 37), `emulator-5554` |
| Izolacja Androida | Osobny pakiet `.integration`, osobne pliki testowe, blokada niewłaściwego wariantu |
| Baza użytkownika po testach | Identyczny SHA-256 jak przed testami, bez odinstalowywania i czyszczenia danych |
| Uruchomienie etapu 6 | Zwykłe APK zaktualizowano przez `adb install -r`; sprawdzono pulpit, formularz, pustą historię, statystyki i Wstecz, bez zapisu do bazy |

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
APK zwykłej aplikacji znajduje się w `build/app/outputs/flutter-apk/app-production-debug.apk` i jest pomijane
przez Git. Projekt iOS nie był uruchamiany ani budowany na Windows.

Weryfikacja etapu 3A obejmuje 33 dodatkowe testy modelu, CRUD, ograniczeń SQLite,
zakresów i pary współrzędnych, wspólnego otwierania i zamykania połączenia,
odmowy obniżenia wersji schematu oraz trwałości danych po ponownym otwarciu pliku.
Warstwa interfejsu pozostała bez zmian; dotychczasowe 25 testów nadal przechodzi.
Pierwsze budowanie po dodaniu wtyczki SQLite zatrzymało się przez stan starego
demona Gradle, który nie widział istniejącego katalogu wtyczki. Po zatrzymaniu go
poleceniem `android\gradlew.bat --stop` standardowe budowanie APK przeszło poprawnie.
Nie wymagało to zmian konfiguracji Androida ani kodu interfejsu.

Samodzielne sprawdzenie samego etapu 3A:

```powershell
flutter test test/models test/data
```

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

Wynik: `build/app/outputs/flutter-apk/app-production-debug.apk`.

Instrukcje oficjalne:
[Android](https://docs.flutter.dev/platform-integration/android/setup),
[instalacja Fluttera](https://docs.flutter.dev/install/manual).

## iOS

Zachowano projekt iOS z nazwą FuelTrack. Uruchamianie i budowanie wymaga macOS
i Xcode: [instrukcja Fluttera](https://docs.flutter.dev/platform-integration/ios/setup).
Warianty wprowadzono na Androidzie do izolacji testów. Przed uruchomieniem na iOS
trzeba przygotować odpowiadający schemat Xcode `production` (domyślny wariant
w pubspec), zgodnie z [instrukcją wariantów iOS](https://docs.flutter.dev/deployment/flavors-ios).
