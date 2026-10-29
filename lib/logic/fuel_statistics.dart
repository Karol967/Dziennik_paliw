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

  late final List<FuelMeasurementInterval> usableIntervals = List.unmodifiable(
    intervals.where((interval) => interval.isUsable),
  );
  late final BigInt measuredDistanceKm = usableIntervals.fold(
    BigInt.zero,
    (sum, interval) => sum + interval.distanceKm,
  );
  late final BigInt measuredVolumeMl = usableIntervals.fold(
    BigInt.zero,
    (sum, interval) => sum + interval.volumeMl,
  );
  late final BigInt measuredRefillCostGrosz = usableIntervals.fold(
    BigInt.zero,
    (sum, interval) => sum + interval.refillCostGrosz,
  );
  late final Set<FuelType> measuredFuelTypes = Set.unmodifiable(
    usableIntervals.map((interval) => interval.start.fuelType),
  );

  /// Nie łączymy spalania oddzielnych poprawnych odcinków różnych paliw.
  /// Szacunkowy koszt w PLN można agregować po ich rozłącznych dystansach.
  bool get hasConsumptionData =>
      usableIntervals.isNotEmpty && measuredFuelTypes.length == 1;

  ExactRatio? get averageConsumptionLitersPer100Km => hasConsumptionData
      ? ExactRatio(measuredVolumeMl, measuredDistanceKm * BigInt.from(10))
      : null;

  ExactRatio? get estimatedCostGroszPer100Km => usableIntervals.isNotEmpty
      ? ExactRatio(
          measuredRefillCostGrosz * BigInt.from(100),
          measuredDistanceKm,
        )
      : null;

  /// Koszt w groszach = ml * grosze/l / 1000, połowa grosza w górę.
  /// BigInt zabezpiecza także iloczyn i sumy przekraczające zakres SQLite INTEGER.
  static BigInt refuelingCostGrosz(Refueling entry) => ExactRatio(
    BigInt.from(entry.volumeMl) * BigInt.from(entry.pricePerLiterGrosz),
    BigInt.from(1000),
  ).roundHalfUp();

  /// Miesiąc w zapisanym przesunięciu strefy danego wpisu, niezależny od telefonu.
  RefuelingTotals monthlyTotals({required int year, required int month}) {
    if (month < 1 || month > 12) {
      throw ArgumentError.value(month, 'month', 'Miesiąc musi być od 1 do 12.');
    }
    return RefuelingTotals(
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
