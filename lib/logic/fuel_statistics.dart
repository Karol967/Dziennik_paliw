// tutaj liczymy wydatki i średnie spalanie z zapisanych tankowań
// sprawdzamy też ile mniej więcej kosztuje przejechanie stu kilometrów

import '../models/fuel_type.dart';
import '../models/refueling.dart';
import 'exact_ratio.dart';

// te powody wyjaśniają dlaczego odcinek nie nadaje się do pomiaru
enum MeasurementExclusion {
  ambiguousTimestamp,
  mixedFuels,
  nonPositiveDistance,
  decreasingOdometer,
}

/// w wydatkach liczymy też tankowania częściowe
class RefuelingTotals {
  // liczy liczbę tankowań i sumuje paliwo oraz wydatki
  factory RefuelingTotals(Iterable<Refueling> entries) {
    var count = 0;
    var volume = BigInt.zero;
    var spent = BigInt.zero;
    var weightedPrice = BigInt.zero;
    // każdy wpis zwiększa liczbę zakupów i łączną ilość paliwa
    for (final entry in entries) {
      count++;
      final ml = BigInt.from(entry.volumeMl);
      volume += ml;
      // sumujemy zaokrąglony koszt każdego zakupu
      spent += FuelStatistics.refuelingCostGrosz(entry);
      // przy średniej cenie liczy się ilość paliwa kupiona po danej cenie
      weightedPrice += ml * BigInt.from(entry.pricePerLiterGrosz);
    }
    return RefuelingTotals._(
      count,
      volume,
      spent,
      // bez paliwa nie da się obliczyć średniej ceny
      volume == BigInt.zero ? null : ExactRatio(weightedPrice, volume),
    );
  }

  const RefuelingTotals._(
    this.count,
    this.volumeMl,
    this.spentGrosz,
    this.weightedPricePerLiterGrosz,
  );

  final int count;
  final BigInt volumeMl;
  final BigInt spentGrosz;

  /// większe tankowania mają większy wpływ na średnią cenę za litr
  /// średnią liczymy z ilości i zapisanych cen
  final ExactRatio? weightedPricePerLiterGrosz;
}

/// odcinek kończy się przy następnym tankowaniu do pełna
/// do sumy wliczamy tankowania po starcie razem z tym ostatnim
class FuelMeasurementInterval {
  FuelMeasurementInterval._({
    required this.start,
    required this.end,
    required this.distanceKm,
    required this.volumeMl,
    required this.refillCostGrosz,
    required Set<FuelType> fuelTypes,
    required this.exclusion,
  }) : fuelTypes = Set.unmodifiable(fuelTypes);

  final Refueling start;
  final Refueling end;
  final BigInt distanceKm;
  final BigInt volumeMl;
  final BigInt refillCostGrosz;
  final Set<FuelType> fuelTypes;
  // tu zapisujemy ewentualny powód pominięcia odcinka
  final MeasurementExclusion? exclusion;
  bool get isUsable => exclusion == null;

  // przeliczamy mililitry na litry i podajemy wynik na sto kilometrów
  ExactRatio? get consumptionLitersPer100Km =>
      isUsable ? ExactRatio(volumeMl, distanceKm * BigInt.from(10)) : null;

  /// szacujemy koszt na podstawie tego ile zapłacono za paliwo dolane na odcinku
  ExactRatio? get estimatedCostGroszPer100Km => isUsable
      ? ExactRatio(refillCostGrosz * BigInt.from(100), distanceKm)
      : null;
}

/// po zmianie listy tankowań liczymy statystyki od nowa
class FuelStatistics {
  // przygotowuje sumy zakupów i odcinki do liczenia spalania
  factory FuelStatistics(Iterable<Refueling> records) {
    // zapamiętujemy listę z chwili tworzenia statystyk
    final entries = List<Refueling>.unmodifiable(records);
    return FuelStatistics._(
      entries,
      // podsumowanie zakupów obejmuje wszystkie wpisy
      RefuelingTotals(entries),
      // odcinki budujemy z całej historii żeby zachować kolejność tankowań
      List.unmodifiable(_buildIntervals(entries)),
    );
  }

  FuelStatistics._(this._entries, this.totals, this.intervals);

  final List<Refueling> _entries;
  final RefuelingTotals totals;
  final List<FuelMeasurementInterval> intervals;
  // gotowe wyniki dla miesiąca i paliwa można wykorzystać ponownie
  final Map<(int, int), RefuelingTotals> _months = {};
  final Map<FuelType, FuelMeasurementSummary> _fuels = {};

  /// bierze poprawne odcinki dla wybranego paliwa
  FuelMeasurementSummary measurementForFuel(FuelType fuel) =>
      _fuels.putIfAbsent(
        fuel,
        () => FuelMeasurementSummary(
          // filtrujemy odcinki dopiero po ich ułożeniu według czasu
          usableIntervals.where((i) => i.start.fuelType == fuel),
        ),
      );

  // do wyników spalania i kosztu trafiają tylko poprawne odcinki
  late final List<FuelMeasurementInterval> usableIntervals = List.unmodifiable(
    intervals.where((interval) => interval.isUsable),
  );
  late final FuelMeasurementSummary measurement = FuelMeasurementSummary(
    usableIntervals,
  );
  BigInt get measuredDistanceKm => measurement.distanceKm;
  BigInt get measuredVolumeMl => measurement.volumeMl;
  BigInt get measuredRefillCostGrosz => measurement.refillCostGrosz;
  Set<FuelType> get measuredFuelTypes => measurement.fuelTypes;

  /// wspólne spalanie ma sens gdy odcinki dotyczą jednego paliwa
  /// koszt można oszacować razem dla odcinków różnych paliw
  bool get hasConsumptionData =>
      usableIntervals.isNotEmpty && measuredFuelTypes.length == 1;

  ExactRatio? get averageConsumptionLitersPer100Km =>
      measurement.consumptionLitersPer100Km;

  ExactRatio? get estimatedCostGroszPer100Km =>
      measurement.estimatedCostGroszPer100Km;

  /// liczy koszt tankowania z ilości paliwa i ceny za litr
  static BigInt refuelingCostGrosz(Refueling entry) => costGroszForUnits(
    volumeMl: entry.volumeMl,
    pricePerLiterGrosz: entry.pricePerLiterGrosz,
  );

  /// liczy koszt do podglądu w formularzu i do statystyk
  static BigInt costGroszForUnits({
    required int volumeMl,
    required int pricePerLiterGrosz,
  }) {
    // do kosztu potrzebujemy dodatniej ilości i ceny
    if (volumeMl <= 0 || pricePerLiterGrosz <= 0) {
      throw ArgumentError('Wymagane dodatnie ilość i cena.');
    }
    // dzielimy przez tysiąc bo ilość jest w mililitrach a cena jest za litr
    return ExactRatio(
      BigInt.from(volumeMl) * BigInt.from(pricePerLiterGrosz),
      BigInt.from(1000),
    // koszt każdego tankowania zaokrąglamy do pełnych groszy
    ).roundHalfUp();
  }

  /// sumuje zakupy w wybranym miesiącu według czasu zapisanego przy tankowaniu
  RefuelingTotals monthlyTotals({required int year, required int month}) {
    if (month < 1 || month > 12) {
      throw ArgumentError.value(month, 'month', 'Miesiąc musi być od 1 do 12.');
    }
    // miesiąc liczymy tylko przy pierwszym zapytaniu o niego
    return _months.putIfAbsent(
      (year, month),
      () => RefuelingTotals(
        _entries.where((entry) {
          final utc = entry.refueledAtUtc;
          // zmiana strefy może przenieść wpis do innego miesiąca tylko blisko jego granicy
          // pomijamy inne dni też po to żeby nie wyjść poza zakres dat
          final local = utc.day == 1 || utc.day >= 28
              ? utc.add(Duration(minutes: entry.utcOffsetMinutes))
              : utc;
          // sprawdzamy miesiąc według godziny zapisanej przy tankowaniu
          return local.year == year && local.month == month;
        }),
      ),
    );
  }

  // układa tankowania po dacie i wyznacza odcinki od pełnego baku do pełnego baku
  static List<FuelMeasurementInterval> _buildIntervals(
    List<Refueling> entries,
  ) {
    // sortujemy kopię od najstarszego żeby przejść trasę po kolei
    final sorted = entries.toList()
      ..sort((a, b) {
        final time = a.refueledAtUtc.compareTo(b.refueledAtUtc);
        return time != 0 ? time : (a.id ?? 0).compareTo(b.id ?? 0);
      });
    // przy tej samej godzinie nie znamy prawdziwej kolejności tankowań
    final timestampCounts = <int, int>{};
    // liczymy ile tankowań ma dokładnie ten sam czas
    for (final entry in sorted) {
      timestampCounts.update(
        entry.refueledAtUtc.millisecondsSinceEpoch,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }
    // sprawdza czy kilka wpisów ma ten sam czas
    bool ambiguous(Refueling entry) =>
        timestampCounts[entry.refueledAtUtc.millisecondsSinceEpoch]! > 1;

    final intervals = <FuelMeasurementInterval>[];
    // pierwszy odcinek zacznie się po napotkaniu pełnego tankowania
    Refueling? start;
    var volume = BigInt.zero;
    var cost = BigInt.zero;
    var fuels = <FuelType>{};
    var hasAmbiguousTime = false;
    var decreasing = false;
    var previousOdometer = 0;
    for (final entry in sorted) {
      if (start != null) {
        // od tego momentu sumujemy każde dolanie paliwa wraz z jego kosztem
        volume += BigInt.from(entry.volumeMl);
        cost += refuelingCostGrosz(entry);
        // zapamiętujemy rodzaje paliwa z całego odcinka
        fuels.add(entry.fuelType);
        // jeden niepewny czas wystarczy żeby kolejność odcinka była niepewna
        hasAmbiguousTime = hasAmbiguousTime || ambiguous(entry);
        // sprawdzamy czy licznik nie cofnął się po drodze
        decreasing = decreasing || entry.odometerKm < previousOdometer;
        previousOdometer = entry.odometerKm;
        // częściowe tankowanie doliczamy i czekamy na następny pełny bak
        if (!entry.fullTank) continue;
        // przejechane kilometry to różnica wskazań licznika na obu końcach
        final distance =
            BigInt.from(entry.odometerKm) - BigInt.from(start.odometerKm);
        // odcinek pomijamy gdy dane nie pozwalają sensownie policzyć spalania
        final exclusion = hasAmbiguousTime
            ? MeasurementExclusion.ambiguousTimestamp
            : fuels.length > 1
            ? MeasurementExclusion.mixedFuels
            : distance <= BigInt.zero
            ? MeasurementExclusion.nonPositiveDistance
            : decreasing
            ? MeasurementExclusion.decreasingOdometer
            : null;
        // zapisujemy też odrzucone odcinki żeby później wyjaśnić brak wyniku
        intervals.add(
          FuelMeasurementInterval._(
            start: start,
            end: entry,
            distanceKm: distance,
            volumeMl: volume,
            refillCostGrosz: cost,
            fuelTypes: fuels,
            exclusion: exclusion,
          ),
        );
      }
      if (entry.fullTank) {
        // pełny bak rozpoczyna kolejny pomiar więc zerujemy ilość i koszt odcinka
        start = entry;
        volume = BigInt.zero;
        cost = BigInt.zero;
        // paliwo z nowego początku służy do sprawdzenia zgodności następnego odcinka
        fuels = {entry.fuelType};
        hasAmbiguousTime = ambiguous(entry);
        decreasing = false;
        previousOdometer = entry.odometerKm;
      }
    }
    return intervals;
  }
}

/// podsumowanie łączy dystans i paliwo z poprawnych odcinków
class FuelMeasurementSummary {
  // zbiera tylko odcinki które nadają się do obliczeń
  FuelMeasurementSummary(Iterable<FuelMeasurementInterval> intervals)
    : intervals = List.unmodifiable(intervals.where((i) => i.isUsable));
  final List<FuelMeasurementInterval> intervals;
  late final Set<FuelType> fuelTypes = Set.unmodifiable(
    intervals.map((i) => i.start.fuelType),
  );
  // sumujemy przejechane kilometry ze wszystkich poprawnych odcinków
  late final BigInt distanceKm = intervals.fold(
    BigInt.zero,
    (sum, i) => sum + i.distanceKm,
  );
  // sumujemy dolane paliwo zanim podzielimy je przez dystans
  late final BigInt volumeMl = intervals.fold(
    BigInt.zero,
    (sum, i) => sum + i.volumeMl,
  );
  // tak samo sumujemy wydatki na uzupełnienia
  late final BigInt refillCostGrosz = intervals.fold(
    BigInt.zero,
    (sum, i) => sum + i.refillCostGrosz,
  );
  // średnią liczymy z łącznej ilości i dystansu dla jednego paliwa
  ExactRatio? get consumptionLitersPer100Km =>
      intervals.isEmpty || fuelTypes.length != 1
      ? null
      : ExactRatio(volumeMl, distanceKm * BigInt.from(10));
  // koszt na sto kilometrów opiera się na łącznym koszcie i dystansie
  ExactRatio? get estimatedCostGroszPer100Km => intervals.isEmpty
      ? null
      : ExactRatio(refillCostGrosz * BigInt.from(100), distanceKm);
}
