import '../models/fuel_type.dart';
import '../models/refueling.dart';
import 'exact_ratio.dart';

enum MeasurementExclusion {
  ambiguousTimestamp,
  mixedFuels,
  nonPositiveDistance,
  decreasingOdometer,
}

/// Zakupy paliwa: sumy obejmują wszystkie przekazane tankowania, także częściowe.
class RefuelingTotals {
  factory RefuelingTotals(Iterable<Refueling> entries) {
    var count = 0;
    var volume = BigInt.zero;
    var spent = BigInt.zero;
    var weightedPrice = BigInt.zero;
    for (final entry in entries) {
      count++;
      final ml = BigInt.from(entry.volumeMl);
      volume += ml;
      spent += FuelStatistics.refuelingCostGrosz(entry);
      weightedPrice += ml * BigInt.from(entry.pricePerLiterGrosz);
    }
    return RefuelingTotals._(
      count,
      volume,
      spent,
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

  /// Średnia ważona ilością, w groszach/litr; null dla pustego zbioru.
  /// Używa zapisanych cen, nie ilorazu zaokrąglonych wydatków i litrów.
  final ExactRatio? weightedPricePerLiterGrosz;
}

/// Odcinek między kolejnymi pełnymi tankowaniami. Początkowe paliwo i jego cena
/// nie wchodzą do volumeMl/refillCostGrosz; końcowe tankowanie wchodzi w całości.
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
  final MeasurementExclusion? exclusion;
  bool get isUsable => exclusion == null;

  ExactRatio? get consumptionLitersPer100Km =>
      isUsable ? ExactRatio(volumeMl, distanceKm * BigInt.from(10)) : null;

  /// Szacunek według cen uzupełnienia paliwa, a nie dokładny koszt paliwa
  /// fizycznie zużytego z baku (nie znamy składu i cen zapasu początkowego).
  ExactRatio? get estimatedCostGroszPer100Km => isUsable
      ? ExactRatio(refillCostGrosz * BigInt.from(100), distanceKm)
      : null;
}

/// Niemutowalny wynik dla migawki rekordów. Po CRUD utwórz nową instancję.
/// Brak dostępu do Fluttera, repozytorium i bazy; nie zapisuje ani nie tworzy danych.
class FuelStatistics {
  factory FuelStatistics(Iterable<Refueling> records) {
    final entries = List<Refueling>.unmodifiable(records);
    return FuelStatistics._(
      entries,
      RefuelingTotals(entries),
      List.unmodifiable(_buildIntervals(entries)),
    );
  }

  FuelStatistics._(this._entries, this.totals, this.intervals);

  final List<Refueling> _entries;
  final RefuelingTotals totals;
  final List<FuelMeasurementInterval> intervals;
  final Map<(int, int), RefuelingTotals> _months = {};
  final Map<FuelType, FuelMeasurementSummary> _fuels = {};

  /// Filtrujemy już poprawne odcinki, nigdy źródłowe rekordy przed ich budową.
  FuelMeasurementSummary measurementForFuel(FuelType fuel) =>
      _fuels.putIfAbsent(
        fuel,
        () => FuelMeasurementSummary(
          usableIntervals.where((i) => i.start.fuelType == fuel),
        ),
      );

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

  /// Nie łączymy spalania oddzielnych poprawnych odcinków różnych paliw.
  /// Szacunkowy koszt w PLN można agregować po ich rozłącznych dystansach.
  bool get hasConsumptionData =>
      usableIntervals.isNotEmpty && measuredFuelTypes.length == 1;

  ExactRatio? get averageConsumptionLitersPer100Km =>
      measurement.consumptionLitersPer100Km;

  ExactRatio? get estimatedCostGroszPer100Km =>
      measurement.estimatedCostGroszPer100Km;

  /// Koszt w groszach = ml * grosze/l / 1000, połowa grosza w górę.
  /// BigInt zabezpiecza także iloczyn i sumy przekraczające zakres SQLite INTEGER.
  static BigInt refuelingCostGrosz(Refueling entry) => costGroszForUnits(
    volumeMl: entry.volumeMl,
    pricePerLiterGrosz: entry.pricePerLiterGrosz,
  );

  /// Ten sam koszt dla podglądu formularza, zanim istnieje kompletny rekord.
  static BigInt costGroszForUnits({
    required int volumeMl,
    required int pricePerLiterGrosz,
  }) {
    if (volumeMl <= 0 || pricePerLiterGrosz <= 0) {
      throw ArgumentError('Wymagane dodatnie ilość i cena.');
    }
    return ExactRatio(
      BigInt.from(volumeMl) * BigInt.from(pricePerLiterGrosz),
      BigInt.from(1000),
    ).roundHalfUp();
  }

  /// Miesiąc w zapisanym przesunięciu strefy danego wpisu, niezależny od telefonu.
  RefuelingTotals monthlyTotals({required int year, required int month}) {
    if (month < 1 || month > 12) {
      throw ArgumentError.value(month, 'month', 'Miesiąc musi być od 1 do 12.');
    }
    return _months.putIfAbsent(
      (year, month),
      () => RefuelingTotals(
        _entries.where((entry) {
          final utc = entry.refueledAtUtc;
          // Przesunięcie do 14 h może zmienić miesiąc tylko na jego granicy.
          // Pozostałych dni nie przesuwamy: to także chroni krańce zakresu
          // DateTime (20 kwietnia / 13 września) przed przepełnieniem daty.
          final local = utc.day == 1 || utc.day >= 28
              ? utc.add(Duration(minutes: entry.utcOffsetMinutes))
              : utc;
          return local.year == year && local.month == month;
        }),
      ),
    );
  }

  static List<FuelMeasurementInterval> _buildIntervals(
    List<Refueling> entries,
  ) {
    final sorted = entries.toList()
      ..sort((a, b) {
        final time = a.refueledAtUtc.compareTo(b.refueledAtUtc);
        return time != 0 ? time : (a.id ?? 0).compareTo(b.id ?? 0);
      });
    // Samo ID nie określa fizycznej kolejności tankowań o tym samym momencie.
    final timestampCounts = <int, int>{};
    for (final entry in sorted) {
      timestampCounts.update(
        entry.refueledAtUtc.millisecondsSinceEpoch,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }
    bool ambiguous(Refueling entry) =>
        timestampCounts[entry.refueledAtUtc.millisecondsSinceEpoch]! > 1;

    final intervals = <FuelMeasurementInterval>[];
    Refueling? start;
    var volume = BigInt.zero;
    var cost = BigInt.zero;
    var fuels = <FuelType>{};
    var hasAmbiguousTime = false;
    var decreasing = false;
    var previousOdometer = 0;
    for (final entry in sorted) {
      if (start != null) {
        volume += BigInt.from(entry.volumeMl);
        cost += refuelingCostGrosz(entry);
        fuels.add(entry.fuelType);
        hasAmbiguousTime = hasAmbiguousTime || ambiguous(entry);
        decreasing = decreasing || entry.odometerKm < previousOdometer;
        previousOdometer = entry.odometerKm;
        if (!entry.fullTank) continue;
        final distance =
            BigInt.from(entry.odometerKm) - BigInt.from(start.odometerKm);
        final exclusion = hasAmbiguousTime
            ? MeasurementExclusion.ambiguousTimestamp
            : fuels.length > 1
            ? MeasurementExclusion.mixedFuels
            : distance <= BigInt.zero
            ? MeasurementExclusion.nonPositiveDistance
            : decreasing
            ? MeasurementExclusion.decreasingOdometer
            : null;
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
        // Każde pełne tankowanie staje się następnym punktem odniesienia,
        // również po pominiętym odcinku. Nie przenosimy jego paliwa dalej.
        start = entry;
        volume = BigInt.zero;
        cost = BigInt.zero;
        fuels = {entry.fuelType};
        hasAmbiguousTime = ambiguous(entry);
        decreasing = false;
        previousOdometer = entry.odometerKm;
      }
    }
    return intervals;
  }
}

/// Wspólna agregacja poprawnych odcinków, według wzorów etapu 4A.
class FuelMeasurementSummary {
  FuelMeasurementSummary(Iterable<FuelMeasurementInterval> intervals)
    : intervals = List.unmodifiable(intervals.where((i) => i.isUsable));
  final List<FuelMeasurementInterval> intervals;
  late final Set<FuelType> fuelTypes = Set.unmodifiable(
    intervals.map((i) => i.start.fuelType),
  );
  late final BigInt distanceKm = intervals.fold(
    BigInt.zero,
    (sum, i) => sum + i.distanceKm,
  );
  late final BigInt volumeMl = intervals.fold(
    BigInt.zero,
    (sum, i) => sum + i.volumeMl,
  );
  late final BigInt refillCostGrosz = intervals.fold(
    BigInt.zero,
    (sum, i) => sum + i.refillCostGrosz,
  );
  ExactRatio? get consumptionLitersPer100Km =>
      intervals.isEmpty || fuelTypes.length != 1
      ? null
      : ExactRatio(volumeMl, distanceKm * BigInt.from(10));
  ExactRatio? get estimatedCostGroszPer100Km => intervals.isEmpty
      ? null
      : ExactRatio(refillCostGrosz * BigInt.from(100), distanceKm);
}
