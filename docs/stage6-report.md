# FuelTrack — raport etapu 6

Data weryfikacji: 30.10.2026. Punkt odniesienia: commit etapu 5B `d90b5fd`
(utworzony po końcowej analizie i przejściu wszystkich 235 dotychczasowych testów).
Zakres: zasoby, wydajność, stabilizacja i testy. Bez nowych funkcji, zależności,
zmiany algorytmów finansowych/spalania, schematu SQLite i wyglądu aplikacji.
Etap 7 nie został rozpoczęty.

## Wykryte problemy i poprawki

1. Historia miała osobny sliver dla każdego miesiąca. Flutter budował pierwszą
   kartę również w miesiącach poza ekranem. Dodatkowo powstawała sformatowana kopia
   każdego modelu przy przebudowie powłoki. Teraz jeden `SliverList.builder`
   obsługuje nagłówki i karty. Lista przechowuje indeksy modeli; teksty powstają
   dopiero dla budowanych kart. Metadane grupowania są odświeżane przy zmianie
   niemutowalnej migawki rekordów. Pulpit mapuje tylko ostatnie tankowanie.
   Zachowano kolejność UTC/id oraz grupowanie według zapisanego przesunięcia UTC.
2. Spóźniony odczyt SQLite mógł zastąpić nowszy wynik CRUD lub pokazać błąd po
   poprawnym zapisie. Kontroler porównuje teraz rewizję danych. Udana mutacja
   usuwa wcześniejszy błąd odczytu. Nie zmieniono transakcji repozytorium.
3. Odpowiedź po `dispose()` mogła nadal zatrzymywać rekordy i wyliczać statystyki;
   można było również zainicjować zapis na zamkniętym kontrolerze. Takie wyniki
   są pomijane i nowe operacje blokowane. Zapis już przekazany do repozytorium
   może się dokończyć, bez przebudowy zamkniętego interfejsu.
4. Listener wywołujący ponownie `load()` podczas pierwszego powiadomienia mógł
   uruchomić drugi odczyt. Future jest teraz przypisany przed powiadomieniem,
   a równoległe wywołania współdzielą jedną operację.
5. Anulowanie/timeout HTTP opierało odłączenie treści na implementacji abort
   klienta. Serwis jawnie anuluje teraz iterator strumienia odpowiedzi i zamyka
   klienta w `finally`. Błąd sprzątania subskrypcji nie zastępuje pierwotnego
   komunikatu i nie blokuje następnej próby. Pozostał limit odpowiedzi 64 KiB.

Nowe testy regresyjne przed poprawkami wykazały siedem niepowodzeń dotyczących
kontrolera i strumienia HTTP. Po poprawkach przechodzą. Siedem prób szybkiego
otwierania tras i dialogów przechodziło również przed zmianami: istniejące
mechanizmy Fluttera wystarczały, więc nie dodano zbędnych blokad nawigacji.

## Audyt istniejących mechanizmów

- **SQLite:** jedna instancja `AppDatabase` na właściciela dziennika, współdzielony
  Future otwierania, zamknięcie przy zwalnianiu właściciela, ponowienie po błędzie
  otwierania. Testy obejmują otwieranie/zamykanie i trwałość plików. Odczyt używa
  `ORDER BY refueled_at_utc_ms DESC, id DESC`. `EXPLAIN QUERY PLAN` w teście FFI
  potwierdza `idx_refuelings_date` bez tymczasowego sortowania. Nie dodano indeksu
  dublującego istniejący ani migracji. CRUD aktualizuje migawkę w RAM bez ponownego
  odczytu całej bazy po każdym zapisie.
- **Statystyki:** jedna migawka `FuelStatistics` na zestaw danych i pamiętane
  wyniki filtrów miesiąca/paliwa. Przełączanie zakładek nie zmienia tej migawki
  ani nie pyta SQLite. CRUD tworzy nową. Nie modyfikowano matematyki etapu 4.
- **Kontrolery formularza:** zwalniane w `dispose()`. Testy sprawdzają zamykanie
  formularzy oraz operacje w toku, a pomiar poniżej obserwuje wybrane klasy po GC.
- **GPS/bateria:** uruchamiany tylko przyciskiem. Anulowalna subskrypcja kończy
  się po pierwszej pozycji, błędzie, anulowaniu lub limicie oczekiwania na pomiar
  (20 s). Brak okresowego odpytywania i lokalizacji w tle. Obsłużone: odmowy,
  wyłączona usługa, przybliżenie, słaba dokładność i nieaktualny pomiar. Brak
  uprawnień Androida do lokalizacji w tle i usługi pierwszoplanowej lokalizacji.
- **Photon:** wyłącznie na żądanie, jedna aktywna operacja, ograniczony cache LRU
  (64 wpisy/24 h), klucz serwer+współrzędne, trafienie cache bez HTTP. Limiter
  procesu 1,1 s, obsługa `Retry-After`, brak automatycznego ponawiania. Atrybucja,
  identyfikacja aplikacji i możliwość zmiany/wyłączenia serwera pozostały.
  Publiczny serwer demonstracyjny nie zapewnia SLA; zasady opisano w README.
- **Offline:** CRUD i statystyki są lokalne; GPS nie wymaga pobierania adresu.
  Błąd HTTP nie blokuje zapisu. Adres w SQLite przetrwa restart; cache odpowiedzi
  w RAM jest ograniczony i po restarcie znika. W etapie 6 nie wysyłano żądań do
  publicznego Photon. Błędy HTTP sprawdzają atrapy, a test offline używa `.invalid`.

## Metodyka pomiaru

Windows, Flutter 3.47.8 / Dart 3.13.7, emulator `Medium_Phone_API_37.0`, Android 17
(API 37), Android x64. Ten sam emulator, rozmiar okna i kontrolowany generator
rekordów przed/po. Jedna sesja porównawcza na wariant, bez pomiaru na fizycznym
telefonie. Dane pochodzą wyłącznie z izolowanych baz pakietu
`pl.edu.fueltrack.fueltrack.integration`; prawdziwy dziennik nie jest zasiewany.

Zestawy: 100, 1000, 5000 dziennych wpisów od stycznia 2010, z pełnymi i częściowymi
tankowaniami. Pomiar SQL i `FuelStatistics`: jedna rozgrzewka i pięć próbek,
poniżej mediany. Historia: liczba istniejących kart po pierwszym otwarciu.
Każdy zestaw: 15 przełączeń zakładek i osiem gestów przewijania. Dla 5000 dodatkowo
30 otwarć/zamknięć pustego formularza i obrót ekranu.

Udało się uruchomić **profile** i standardowy rejestrator klatek
`IntegrationTestWidgetsFlutterBinding.watchPerformance`. Pamięć zmierzono przez
lokalne RPC VM Service (`getAllocationProfile` z `gc:true`, `memoryUsage`) i
`ProcessInfo.currentRss`. To instrumentacja testowa, niewłączona do aplikacji.
MiB = 1 048 576 bajtów. Sterta Dart po GC i RSS całego procesu to różne wielkości;
RSS obejmuje też silnik, kod natywny, bufory i samą instrumentację, nie jest PSS.

Próba automatycznego nagrania DevTools przez `flutter drive --profile-memory`
zakończyła się błędem SDK `There are no registered methods for service
"flutterMemoryInfo"`. Dodatkowy DDS reklamował URI hosta nieosiągalny z emulatora.
Częściowego nagrania DevTools nie użyto w porównaniu. Pełne próby wykonano bez
tej opcji, z `--no-dds` i opisanym lokalnym pomiarem VM. Nie deklarujemy kompletnej
sesji GUI DevTools ani analizy wszystkich referencji na stercie.

## Wyniki Android profile: pamięć i operacje

| Wpisy | Karty przed → po | Sterta Dart MiB przed → po | RSS MiB przed → po | Odczyt ms przed → po | Statystyki ms przed → po |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 100 | 8 → 5 | 15,666 → 15,397 | 293,609 → 284,176 | 10,868 → 15,216 | 0,815 → 0,963 |
| 1000 | 37 → 5 | 18,709 → 15,828 | 299,172 → 293,363 | 26,952 → 29,660 | 4,115 → 4,226 |
| 5000 | 170 → 6 | 32,264 → 17,434 | 332,531 → 300,617 | 66,482 → 63,036 | 31,796 → 31,027 |

Przy 5000 wpisów obserwowana sterta jest mniejsza o około 46%. To wynik tej
kontrolowanej próby, nie gwarancja dla każdego urządzenia. SQL i matematyka nie
były optymalizowane; różnic ich czasów nie traktujemy jako wykazanego przyspieszenia.
Wyliczenie statystyk dla 5000 wpisów nadal zajmuje około 31 ms synchronicznie.
Migawka jest współdzielona i nie jest liczona przy każdym przełączeniu zakładki.

## Wyniki klatek Android profile

| Operacja / wpisy | Średni build ms przed → po | p90 build ms przed → po | Średni raster ms przed → po |
| --- | ---: | ---: | ---: |
| Zakładki / 100 | 2,774 → 3,641 | 8,717 → 9,227 | 12,372 → 16,642 |
| Zakładki / 1000 | 5,901 → 2,636 | 28,522 → 7,313 | 11,022 → 13,555 |
| Zakładki / 5000 | 13,080 → 2,403 | 78,227 → 9,577 | 10,804 → 10,488 |
| Przewijanie / 100 | 1,512 → 1,899 | 3,091 → 3,644 | 33,856 → 36,039 |
| Przewijanie / 1000 | 1,342 → 1,286 | 2,797 → 2,548 | 31,057 → 31,870 |
| Przewijanie / 5000 | 1,856 → 1,484 | 4,050 → 2,529 | 30,420 → 33,450 |

Przy przełączaniu zakładek z 5000 wpisów rejestrator zebrał po 104 klatki;
przekroczenia budżetu build spadły z 15 do 3, raster z 14 do 13. Podczas
przewijania było 392/391 klatek i 332/340 przekroczeń budżetu raster. Zmiana
usuwa narastający koszt budowania historii, lecz **nie wykazuje poprawy całej
rasteryzacji przewijania ani stałych 60 FPS**. Emulator ma wyraźny koszt
rasteryzacji i zmienność obciążenia hosta. Przed wnioskami o płynności na telefonie
potrzebne są powtórzenia na fizycznym urządzeniu. Surowe próbki zawierają także
p99, najgorsze klatki, GC i czasy poszczególnych klatek.

## Powtarzane formularze i ograniczenia wniosków

Przy 5000 wpisów po 10/20/30 zamknięciach formularza:

| Pomiar | Przed zmianami | Po zmianach |
| --- | --- | --- |
| Sterta Dart, bajty | 34 182 256 / 34 187 728 / 34 194 032 | 18 618 256 / 18 623 408 / 18 630 000 |
| RSS procesu, bajty | 383 836 160 / 380 473 344 / 378 667 008 | 316 825 600 / 347 947 008 / 355 897 344 |
| Instancje każdej obserwowanej klasy po GC | 0 / 0 / 0 | 0 / 0 / 0 |

Obserwowane klasy: `TextEditingController`, `LocationController`,
`_RefuelingFormScreenState`, `GeolocatorLocationService`, `HttpGeocodingService`.
Już wersja przed zmianami nie zatrzymywała ich w tej próbie. Nie twierdzimy, że
naprawiono wyciek formularza. Brak tych instancji i mała zmiana sterty w próbie
nie dowodzą braku wszystkich wycieków; RSS po zmianach rośnie w tym fragmencie
i obejmuje alokacje silnika/hosta, których nie przypisujemy bez dalszej analizy
do konkretnej przyczyny. Nie mierzono rzeczywistego zużycia baterii.

Historia nadal utrzymuje wszystkie modele i indeksy w RAM: pamięć rośnie liniowo
z liczbą rekordów. Nie dodano paginacji, isolate ani dodatkowych warstw cache.
Próba 5000 wpisów uzasadnia leniwe karty, ale nie ocenia zbiorów rzędu 100 tys.

## Pomocniczy pomiar hosta

Windows, SQLite FFI w pamięci, testy widgetowe; to nie pomiar FPS urządzenia.
Czas 15 przełączeń jest czasem ściennym uruchomienia testu z wirtualnym zegarem
widgetów, użytecznym jedynie w ramach tej samej metodyki.

| Wpisy | Karty przed → po | Odczyt ms przed → po | Statystyki ms przed → po | 15 przełączeń ms przed → po |
| ---: | ---: | ---: | ---: | ---: |
| 100 | 7 → 4 | 1,760 → 2,777 | 3,103 → 4,060 | 1391,767 → 1329,652 |
| 1000 | 36 → 4 | 4,694 → 4,589 | 6,720 → 7,618 | 2228,645 → 815,568 |
| 5000 | 168 → 4 | 15,149 → 13,441 | 17,808 → 16,665 | 5096,959 → 789,801 |

## Surowe wyniki i odtwarzanie pomiarów

- [Host przed](performance/stage6-before-host.json), [host po](performance/stage6-after-host.json).
- [Android profile przed](performance/stage6-before-profile.json), [Android profile po](performance/stage6-after-profile.json).

Generator jest tylko w `test/support/performance_records.dart`. Nie działa przy
normalnym uruchomieniu. Punkt odniesienia zmierzono na kodzie aplikacji `d90b5fd`
z dodaną tą samą instrumentacją testową, zanim wprowadzono poprawki produkcyjne.
Po zmianach pomiar można powtórzyć w PowerShell:

```powershell
flutter test test/performance_test.dart --no-pub --dart-define=FUELTRACK_BENCHMARK=after
$fueltrackRun = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
flutter drive --profile --no-dds --flavor integration -d emulator-5554 --keep-app-running --driver=test_driver/performance_driver.dart --target=integration_test/performance_test.dart --no-pub --dart-define=FUELTRACK_BENCHMARK=after "--dart-define=FUELTRACK_TEST_RUN=$fueltrackRun"
```

Raporty trafiają do `.dart_tool/stage6-after-{host,profile}.json`. Opcja
`--keep-app-running` zapobiega domyślnemu odinstalowaniu pakietu przez `drive`.
Parametr `before` jedynie opisuje wynik i luzuje asercję liczby kart w teście
hosta; **nie cofa kodu**. Użycie go na nowym kodzie nie odtwarza starej wersji.
Gradle i testy blokują wykonanie integracji na zwykłym pakiecie aplikacji.

## Weryfikacja funkcjonalna

| Sprawdzenie | Wynik |
| --- | --- |
| Formatowanie | 75 plików Dart, 0 zmian |
| `flutter analyze --no-pub` | Brak problemów |
| `flutter test --no-pub` | 265/265, wszystkie przeszły |
| Android: zapis i odczyt po restarcie | `create / verify`: 2/2 |
| Android: pełny CRUD i kolejne restarty | `create / verify / empty`: 3/3 |
| Android: statystyki, edycja, usunięcie i restart | `create / verify / deleted`: 3/3 |
| Android: HTTP, ręczny adres, restart i offline | `create / verify / offline`: 3/3 |
| Android: GPS | `create / verify / denied / forever / disabled / approximate`: 6/6 |
| Profile przed i po | Oba przebiegi 100/1000/5000, formularze i obrót zakończone poprawnie |
| `flutter build apk --debug --no-pub` | Poprawne APK `production`, bez nowych uprawnień |
| Zwykła aplikacja Android 17 | Aktualizacja przez `adb install -r`, zimny start `Status: ok` |
| Kontrola po instalacji | Pulpit, pusty formularz, pusta historia, statystyki i Wstecz działają; log awarii uruchomionego procesu pusty |
| Baza użytkownika | Identyczna suma SHA-256 przed testami, po integracjach i po uruchomieniu nowego APK |

Razem **17/17 faz funkcjonalnych Androida** na pakiecie `.integration`.
Próba offline miała potwierdzone `wifi_on=0`, `mobile_data=0`; stan sieci
przywrócono w `finally`. Po GPS przywrócono włączoną lokalizację i zakończono
pomocnicze podawanie współrzędnych emulatora. Uprawnienia testów zmieniano tylko
dla FuelTrack Test. Przejściowy problem połączenia ADB podczas regresji nie
przeszkodził w zakończeniu faz z kodem 0; nie wymagał resetu aplikacji ani danych.

APK: `build/app/outputs/flutter-apk/app-production-debug.apk`. AAPT potwierdził
pakiet `pl.edu.fueltrack.fueltrack`, uprawnienia INTERNET/FINE/COARSE i brak
ACCESS_BACKGROUND_LOCATION oraz FOREGROUND_SERVICE/FOREGROUND_SERVICE_LOCATION.
Zrzut pustego formularza został obejrzany; polski interfejs i turkusowy motyw
pozostały poprawne. Kontrola zwykłej aplikacji nie zapisywała wpisów ani nie
wywoływała GPS/HTTP. Sieć i lokalizacja emulatora na koniec: Wi-Fi=1, dane=1,
lokalizacja=true. Zwykła aplikacja pozostała uruchomiona na pulpicie.

Rzeczywista baza przed/po:
`8d055fdfcab51ca616b2ac8210af03b712e16fdbd8f344323c689241849787fb`.
Nie odinstalowywano zwykłej aplikacji i nie czyszczono jej danych. Końcowe
formatowanie i analiza przeszły; pełne 265 testów wykonano na końcowej wersji
kodu (późniejsze zmiany dotyczyły wyłącznie dokumentacji). iOS nie był budowany
ani uruchamiany na Windows. Podczas kompilacji Gradle występowało ostrzeżenie
Javy o `System::load`; kompilacje kończyły się poprawnie bez zmiany konfiguracji.

Nowe 30 testów hosta: 11 zasobów/asynchronii, 7 szybkiej nawigacji, 9 układów
i danych historii, 3 zestawy wydajności. Razem z dotychczasowymi: **265 testów**.
Układy 320×480, 640×320, 1024×800, skala tekstu 1×/2×, sześć ekranów, długie
nazwy/notatki/adresy oraz pole adresu z klawiaturą. Testy sprawdzają również
grupowanie na granicy miesiąca z przesunięciami UTC ±14 h i zmianę migawki danych.
Nie stwierdzono przepełnień ani błędów renderowania w tych scenariuszach.

Dotychczasowe testy hosta ponownie sprawdzają walidację (puste pola, zakresy,
ujemne wartości, precyzję, przecinek/kropkę, chronologię, daty historyczne i ten
sam przebieg), zabezpieczenie wielokrotnego zapisu i potwierdzenie porzucania
zmian. Testy rzeczywistych plików SQLite obejmują CRUD, integralność, brakujące
rekordy, restart i błędy. Testy matematyczne obejmują grosze/zaokrąglanie, sumy,
miesiące, cenę ważoną, pełne/częściowe odcinki, brak danych, paliwa mieszane
i ponowne wyliczenie po edycji/usunięciu.

GPS z atrapą platformy obejmuje timeout, anulowanie, słabą dokładność, stary
pomiar, ponowienie i spóźnione odpowiedzi. Testy formularza sprawdzają zachowanie
GPS podczas edycji, odrzucenie słabego pomiaru, usunięcie pozycji i zapis bez GPS.
HTTP z atrapami obejmuje 400/429/500, błędny JSON, timeout, limit odpowiedzi,
cache/TTL/LRU, limiter, ponowienie, anulowanie, ręczną poprawę adresu i ochronę
przed spóźnioną odpowiedzią. Przypadków tych nie wywoływano sztucznie na publicznym
serwerze. Natywne testy służą sprawdzeniu wtyczek, systemowych uprawnień,
SQLite i zimnych restartów, nie zastępują kontrolowanych testów błędów HTTP.

## Samodzielne sprawdzenie

1. Uruchom `flutter run -d emulator-5554`. Zwykły wariant zachowuje dotychczasowy
   dziennik. Wpisy dodawane ręcznie są rzeczywistymi danymi; do prób na fikcyjnych
   wpisach użyj `flutter run --flavor integration -d emulator-5554` (FuelTrack Test).
2. Dodaj tankowanie z przecinkiem, bez GPS/adresu. Sprawdź historię, szczegóły,
   ostatnie tankowanie i statystyki. Zamknij i uruchom aplikację ponownie.
3. Sprawdź edycję, anulowanie usuwania i potwierdzenie usunięcia w dzienniku
   testowym. Zmień miesiąc, przełącz zakładki i użyj systemowego Wstecz.
4. Wyłącz Wi-Fi i dane: zapis, edycja, historia i statystyki pozostają dostępne.
   Próba adresu bez cache ma pokazać błąd i pozwolić zapisać dane. Przywróć sieć.
5. GPS wywołaj świadomie przyciskiem; sprawdź odmowę i wyłączoną lokalizację,
   ponowienie oraz usunięcie pozycji. Na emulatorze ustaw punkt w Extended Controls.
   Pobranie adresu jest oddzielną czynnością; unikaj wielokrotnego odpytywania
   publicznej usługi. Kody 400/429/500 sprawdzają testy z atrapami, nie serwer.
6. Zwiększ czcionkę, obróć ekran, wpisz długą notatkę i sprawdź przewijanie
   z klawiaturą. Pełne testy hosta: `flutter test --no-pub`; analiza: `flutter analyze`.

## Jak przedstawić oszczędzanie zasobów prowadzącemu

Na ekranie historii budowane jest kilka kart zamiast pierwszej karty każdego
miesiąca, a sformatowane dane powstają tylko dla potrzebnych widoków. Pokaż
kontrolowane porównanie 5000 rekordów i surowe próbki, z ograniczeniami emulatora.
SQLite współdzieli połączenie i indeks sortowania; statystyki współdzielą
migawkę zamiast przeliczać się przy każdym kliknięciu zakładki. Kontrolery,
subskrypcje GPS i HTTP mają jawne sprzątanie. GPS działa wyłącznie na żądanie,
bez śledzenia w tle, a ograniczony cache i limiter zmniejszają liczbę transmisji.
To konkretne mechanizmy oszczędzania pamięci i pracy urządzenia. Korzyść dla
baterii wynika z ograniczenia aktywności, nie z pomiaru procentów zużycia baterii.
