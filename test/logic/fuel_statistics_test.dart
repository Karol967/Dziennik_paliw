import 'package:flutter_test/flutter_test.dart';
import 'package:fueltrack/logic/exact_ratio.dart';
import 'package:fueltrack/logic/fuel_statistics.dart';
import 'package:fueltrack/models/fuel_type.dart';
import 'package:fueltrack/models/refueling.dart';

Refueling record({
  int day = 1,
  int odometer = 10000,
  int ml = 45000,
  int price = 600,
  bool full = true,
  FuelType fuel = FuelType.petrol,
  int? id,
  DateTime? instant,
  int offset = 60,
}) => Refueling(
  id: id,
  refueledAtUtc: instant ?? DateTime.utc(2025, 1, day, 12),
  utcOffsetMinutes: offset,
  odometerKm: odometer,
  volumeMl: ml,
  pricePerLiterGrosz: price,
  fuelType: fuel,
  fullTank: full,
);

void expectRatio(ExactRatio? actual, int numerator, [int denominator = 1]) {
  expect(actual, isNotNull);
  expect(
    actual!.numerator * BigInt.from(denominator),
    BigInt.from(numerator) * actual.denominator,
  );
}

void expectUnavailable(FuelStatistics result) {
  expect(result.averageConsumptionLitersPer100Km, isNull);
  expect(result.estimatedCostGroszPer100Km, isNull);
}

void main() {
  group('Dokładne jednostki i zaokrąglenia', () {
    test('Ułamki zachowują precyzję i zaokrąglają połowę w górę', () {
      final third = ExactRatio(BigInt.one, BigInt.from(3));
      expect(third.roundHalfUp(decimalPlaces: 2), BigInt.from(33));
      expect(
        ExactRatio(BigInt.two, BigInt.from(3)).roundHalfUp(decimalPlaces: 2),
        BigInt.from(67),
      );
      expect(
        ExactRatio(BigInt.one, BigInt.from(8)).roundHalfUp(decimalPlaces: 2),
        BigInt.from(13),
      );
      expect(
        ExactRatio(BigInt.zero, BigInt.from(9)).roundHalfUp(),
        BigInt.zero,
      );
      expect(
        ExactRatio(BigInt.from(6), BigInt.from(8)).numerator,
        BigInt.from(3),
      );
    });

    test('Niepoprawne ułamki i ujemna precyzja są odrzucane', () {
      expect(() => ExactRatio(-BigInt.one, BigInt.one), throwsArgumentError);
      expect(() => ExactRatio(BigInt.one, BigInt.zero), throwsArgumentError);
      expect(() => ExactRatio(BigInt.one, -BigInt.one), throwsArgumentError);
      expect(
        () => ExactRatio(BigInt.one, BigInt.two).roundHalfUp(decimalPlaces: -1),
        throwsArgumentError,
      );
    });

    test('42,501 l po 6,49 zł daje 275,83 zł', () {
      expect(
        FuelStatistics.refuelingCostGrosz(record(ml: 42501, price: 649)),
        BigInt.from(27583),
      );
      expect(
        FuelStatistics.refuelingCostGrosz(record(ml: 1000, price: 649)),
        BigInt.from(649),
      );
    });

    for (final sample in [
      (499, 0),
      (500, 1),
      (501, 1),
      (1499, 1),
      (1500, 2),
      (1501, 2),
    ]) {
      test('1 ml po ${sample.$1} gr/l: koszt ${sample.$2} gr', () {
        expect(
          FuelStatistics.refuelingCostGrosz(record(ml: 1, price: sample.$1)),
          BigInt.from(sample.$2),
        );
      });
    }

    test(
      'Wydatki sumują zaokrąglone tankowania, nie zaokrąglają sumy iloczynów',
      () {
        final totals = FuelStatistics([
          record(ml: 1, price: 500),
          record(day: 2, ml: 1, price: 500),
        ]).totals;
        expect(totals.spentGrosz, BigInt.two);
        expect(totals.volumeMl, BigInt.two);
        expectRatio(totals.weightedPricePerLiterGrosz, 500);
      },
    );

    test(
      'Iloczyny i sumy maksymalnych wartości SQLite nie przepełniają int64',
      () {
        const max = 9223372036854775807;
        final entry = record(ml: max, price: max);
        expect(
          FuelStatistics.refuelingCostGrosz(entry),
          BigInt.parse('85070591730234615847396907784232501'),
        );
        final totals = FuelStatistics([
          entry,
          record(day: 2, ml: max, price: max),
        ]).totals;
        expect(totals.volumeMl, BigInt.parse('18446744073709551614'));
        expect(
          totals.spentGrosz,
          BigInt.parse('170141183460469231694793815568465002'),
        );
        expectRatio(totals.weightedPricePerLiterGrosz, max);
      },
    );

    test('Ważona cena wynika z ilości i cen, również gdy wydatek zaokrągla się do zera', () {
      final totals = FuelStatistics([record(ml: 1, price: 499)]).totals;
      expect(totals.spentGrosz, BigInt.zero);
      expectRatio(totals.weightedPricePerLiterGrosz, 499);
    });
  });

  group('Sumy i miesiące', () {
    test('Wszystkie zakupy wchodzą do sum, a cena jest ważona litrami', () {
      final totals = FuelStatistics([
        record(ml: 40000, price: 600, full: false),
        record(day: 2, ml: 10000, price: 800, fuel: FuelType.lpg),
      ]).totals;
      expect(totals.count, 2);
      expect(totals.volumeMl, BigInt.from(50000));
      expect(totals.spentGrosz, BigInt.from(32000));
      expectRatio(totals.weightedPricePerLiterGrosz, 640);
    });

    test(
      'Cena ważona zachowuje ułamek zamiast przedwczesnego zaokrąglenia',
      () {
        final price = FuelStatistics([
          record(ml: 1000, price: 600),
          record(day: 2, ml: 2000, price: 700),
        ]).totals.weightedPricePerLiterGrosz;
        expectRatio(price, 2000, 3);
        expect(price!.roundHalfUp(), BigInt.from(667));
      },
    );

    test(
      'Wybrany miesiąc i rok filtrują wszystkie zakupy, także częściowe',
      () {
        final statistics = FuelStatistics([
          record(instant: DateTime.utc(2024, 1, 10), ml: 10000, price: 800),
          record(instant: DateTime.utc(2025, 1, 10), ml: 40000, price: 600),
          record(
            instant: DateTime.utc(2025, 1, 20),
            ml: 10000,
            price: 800,
            full: false,
          ),
          record(instant: DateTime.utc(2025, 2, 10), ml: 20000, price: 700),
        ]);
        final january = statistics.monthlyTotals(year: 2025, month: 1);
        expect(january.count, 2);
        expect(january.volumeMl, BigInt.from(50000));
        expect(january.spentGrosz, BigInt.from(32000));
        expectRatio(january.weightedPricePerLiterGrosz, 640);
        expect(
          statistics.monthlyTotals(year: 2024, month: 1).spentGrosz,
          BigInt.from(8000),
        );
        final empty = statistics.monthlyTotals(year: 2026, month: 1);
        expect(empty.count, 0);
        expect(empty.volumeMl, BigInt.zero);
        expect(empty.spentGrosz, BigInt.zero);
        expect(empty.weightedPricePerLiterGrosz, isNull);
        for (final month in [-1, 0, 13]) {
          expect(
            () => statistics.monthlyTotals(year: 2025, month: month),
            throwsArgumentError,
          );
        }
      },
    );

    test(
      'Granice miesięcy i lat korzystają ze strefy zapisanej w rekordzie',
      () {
        final statistics = FuelStatistics([
          record(
            instant: DateTime.utc(2025, 1, 31, 23, 30),
            offset: 120,
            ml: 1000,
            price: 600,
          ),
          record(
            instant: DateTime.utc(2025, 2, 1, 0, 30),
            offset: -120,
            ml: 1000,
            price: 700,
          ),
          record(
            instant: DateTime.utc(2024, 12, 31, 23, 30),
            offset: 60,
            ml: 1000,
            price: 800,
          ),
        ]);
        expect(
          statistics.monthlyTotals(year: 2025, month: 1).spentGrosz,
          BigInt.from(1500),
        );
        expect(
          statistics.monthlyTotals(year: 2025, month: 2).spentGrosz,
          BigInt.from(600),
        );
        expect(statistics.monthlyTotals(year: 2024, month: 12).count, 0);
      },
    );
  });

  group('Pomiar między pełnymi tankowaniami', () {
    test('Grupowanie miesięcy obsługuje także krańce zakresu dat modelu', () {
      final statistics = FuelStatistics([
        record(
          instant: DateTime.fromMillisecondsSinceEpoch(
            -8640000000000000,
            isUtc: true,
          ),
          offset: -840,
          ml: 1000,
          price: 600,
        ),
        record(
          instant: DateTime.fromMillisecondsSinceEpoch(
            8640000000000000,
            isUtc: true,
          ),
          offset: 840,
          ml: 1000,
          price: 700,
        ),
      ]);
      expect(
        statistics.monthlyTotals(year: -271821, month: 4).spentGrosz,
        BigInt.from(600),
      );
      expect(
        statistics.monthlyTotals(year: 275760, month: 9).spentGrosz,
        BigInt.from(700),
      );
    });

    test('Dwa pełne tankowania: początkowe paliwo i cena są wyłączone', () {
      final statistics = FuelStatistics([
        record(ml: 55000, price: 900),
        record(day: 2, odometer: 10500, ml: 40000, price: 600),
      ]);
      expect(statistics.usableIntervals, hasLength(1));
      expect(statistics.measuredVolumeMl, BigInt.from(40000));
      expect(statistics.measuredDistanceKm, BigInt.from(500));
      expect(statistics.measuredRefillCostGrosz, BigInt.from(24000));
      expectRatio(statistics.averageConsumptionLitersPer100Km, 8);
      expectRatio(statistics.estimatedCostGroszPer100Km, 4800);
    });

    test(
      'Częściowe tankowania i końcowe pełne wchodzą do paliwa i kosztu odcinka',
      () {
        final statistics = FuelStatistics([
          record(ml: 45000, price: 800),
          record(day: 2, odometer: 10200, ml: 15000, price: 600, full: false),
          record(day: 3, odometer: 10500, ml: 25000, price: 700),
        ]);
        expectRatio(statistics.averageConsumptionLitersPer100Km, 8);
        expect(statistics.measuredRefillCostGrosz, BigInt.from(26500));
        expect(statistics.totals.spentGrosz, BigInt.from(62500));
        expectRatio(statistics.estimatedCostGroszPer100Km, 5300);
      },
    );

    test(
      'Nierówne odcinki: 40 l/500 km i 90 l/1500 km dają 6,50, a nie 7,00',
      () {
        final statistics = FuelStatistics([
          record(),
          record(day: 2, odometer: 10500, ml: 40000, price: 600),
          record(day: 3, odometer: 12000, ml: 90000, price: 700),
        ]);
        expect(statistics.usableIntervals, hasLength(2));
        expectRatio(
          statistics.usableIntervals.first.consumptionLitersPer100Km,
          8,
        );
        expectRatio(
          statistics.usableIntervals.last.consumptionLitersPer100Km,
          6,
        );
        expectRatio(statistics.averageConsumptionLitersPer100Km, 13, 2);
        expect(statistics.measuredDistanceKm, BigInt.from(2000));
        expect(statistics.measuredVolumeMl, BigInt.from(130000));
        expectRatio(statistics.estimatedCostGroszPer100Km, 4350);
      },
    );

    test(
      'Zakupy przed pierwszym pełnym i otwarty koniec nie wpływają na pomiar',
      () {
        final statistics = FuelStatistics([
          record(odometer: 9900, ml: 5000, full: false),
          record(day: 2),
          record(day: 3, odometer: 10500, ml: 40000),
          record(day: 4, odometer: 10600, ml: 10000, full: false),
        ]);
        expectRatio(statistics.averageConsumptionLitersPer100Km, 8);
        expect(statistics.measuredVolumeMl, BigInt.from(40000));
        expect(statistics.totals.count, 4);
        expect(statistics.totals.volumeMl, BigInt.from(100000));
      },
    );

    test('Brak tankowań: znane sumy są zerowe, średnie niedostępne', () {
      final statistics = FuelStatistics([]);
      expect(statistics.totals.count, 0);
      expect(statistics.totals.volumeMl, BigInt.zero);
      expect(statistics.totals.spentGrosz, BigInt.zero);
      expect(statistics.totals.weightedPricePerLiterGrosz, isNull);
      expect(statistics.intervals, isEmpty);
      expectUnavailable(statistics);
    });

    test(
      'Jedno pełne i dowolne częściowe nie wystarczają do zamknięcia pomiaru',
      () {
        for (final records in [
          [record()],
          [record(full: false), record(day: 2, full: false)],
          [record(), record(day: 2, odometer: 10100, full: false)],
          [record(full: false), record(day: 2)],
        ]) {
          final statistics = FuelStatistics(records);
          expect(statistics.intervals, isEmpty);
          expectUnavailable(statistics);
        }
      },
    );

    test('Zerowy dystans jest pomijany, a zamykające pełne daje nowy punkt startowy', () {
      final statistics = FuelStatistics([
        record(),
        record(day: 2, ml: 10000),
        record(day: 3, odometer: 10500, ml: 30000),
      ]);
      expect(
        statistics.intervals.first.exclusion,
        MeasurementExclusion.nonPositiveDistance,
      );
      expect(statistics.intervals.first.consumptionLitersPer100Km, isNull);
      expect(statistics.intervals.first.estimatedCostGroszPer100Km, isNull);
      expect(statistics.usableIntervals, hasLength(1));
      expectRatio(statistics.averageConsumptionLitersPer100Km, 6);
      expect(statistics.measuredVolumeMl, BigInt.from(30000));
      expectUnavailable(FuelStatistics([record(), record(day: 2)]));
    });

    test('Równe przebiegi przy częściowym tankowaniu nie wykluczają poprawnego odcinka', () {
      final statistics = FuelStatistics([
        record(),
        record(day: 2, ml: 10000, full: false),
        record(day: 3, odometer: 10500, ml: 30000),
      ]);
      expectRatio(statistics.averageConsumptionLitersPer100Km, 8);
    });

    test(
      'Historyczne wpisy są sortowane po UTC, a wejście pozostaje niezmienione',
      () {
        final first = record(id: 99, offset: 840);
        final last = record(
          day: 3,
          id: 1,
          offset: -720,
          odometer: 10500,
          ml: 25000,
          price: 700,
        );
        final partial = record(
          day: 2,
          id: 50,
          odometer: 10200,
          ml: 15000,
          price: 600,
          full: false,
        );
        final input = [last, first, partial];
        final statistics = FuelStatistics(input);
        expect(input, [last, first, partial]);
        expect(statistics.intervals.single.start.id, 99);
        expect(statistics.intervals.single.end.id, 1);
        expectRatio(statistics.averageConsumptionLitersPer100Km, 8);
        input.clear();
        expect(statistics.totals.count, 3);
        expect(() => statistics.intervals.clear(), throwsUnsupportedError);
        expect(
          () => statistics.usableIntervals.clear(),
          throwsUnsupportedError,
        );
        expect(
          () => statistics.intervals.single.fuelTypes.clear(),
          throwsUnsupportedError,
        );
      },
    );

    test('Spadek licznika wewnątrz odcinka jest odrzucany mimo dodatniej różnicy końców', () {
      final statistics = FuelStatistics([
        record(),
        record(day: 2, odometer: 9900, full: false),
        record(day: 3, odometer: 10500, ml: 40000),
        record(day: 4, odometer: 11000, ml: 30000),
      ]);
      expect(
        statistics.intervals.first.exclusion,
        MeasurementExclusion.decreasingOdometer,
      );
      expectRatio(statistics.averageConsumptionLitersPer100Km, 6);
      final negative = FuelStatistics([
        record(),
        record(day: 2, odometer: 9000),
      ]);
      expect(
        negative.intervals.single.exclusion,
        MeasurementExclusion.nonPositiveDistance,
      );
      expectUnavailable(negative);
    });

    test('Identyczny moment nie wymusza kolejności z ID; późniejszy pewny odcinek działa', () {
      final statistics = FuelStatistics([
        record(id: 1),
        record(day: 2, id: 20, odometer: 10200, full: false),
        record(day: 2, id: 21, odometer: 10500),
        record(day: 3, id: 2, odometer: 11000),
        record(day: 4, id: 3, odometer: 11500, ml: 30000),
      ]);
      expect(statistics.intervals.map((i) => i.exclusion), [
        MeasurementExclusion.ambiguousTimestamp,
        MeasurementExclusion.ambiguousTimestamp,
        null,
      ]);
      expectRatio(statistics.averageConsumptionLitersPer100Km, 6);
    });

    test('Dystans i paliwo przy maksimum int64 nie tracą precyzji', () {
      const max = 9223372036854775807;
      final statistics = FuelStatistics([
        record(odometer: 0),
        record(day: 2, odometer: max, ml: max, price: 1),
      ]);
      expect(statistics.measuredDistanceKm, BigInt.from(max));
      expectRatio(statistics.averageConsumptionLitersPer100Km, 1, 10);
    });

    test('Koszt 100 km korzysta z zaokrąglonych kosztów zakupów i zachowuje ułamek', () {
      final statistics = FuelStatistics([
        record(),
        record(day: 2, ml: 1, price: 500, full: false),
        record(day: 3, odometer: 10500, ml: 1, price: 500),
      ]);
      expect(statistics.measuredRefillCostGrosz, BigInt.two);
      expectRatio(statistics.estimatedCostGroszPer100Km, 2, 5);
      expectRatio(statistics.averageConsumptionLitersPer100Km, 1, 2500);
    });
  });

  group('Rodzaje paliwa', () {
    test('Mieszany odcinek jest pomijany, zakupy pozostają w sumach, dalszy pomiar wraca', () {
      final statistics = FuelStatistics([
        record(),
        record(
          day: 2,
          odometer: 10200,
          ml: 10000,
          full: false,
          fuel: FuelType.lpg,
        ),
        record(day: 3, odometer: 10500, ml: 30000),
        record(day: 4, odometer: 11000, ml: 30000),
      ]);
      expect(
        statistics.intervals.first.exclusion,
        MeasurementExclusion.mixedFuels,
      );
      expect(statistics.totals.count, 4);
      expect(statistics.totals.volumeMl, BigInt.from(115000));
      expect(statistics.usableIntervals, hasLength(1));
      expectRatio(statistics.averageConsumptionLitersPer100Km, 6);
      expectRatio(statistics.estimatedCostGroszPer100Km, 3600);
    });

    test('Zmiana paliwa pomiędzy samymi pełnymi również wyklucza pomiar', () {
      final statistics = FuelStatistics([
        record(),
        record(day: 2, odometer: 10500, fuel: FuelType.diesel),
      ]);
      expect(
        statistics.intervals.single.exclusion,
        MeasurementExclusion.mixedFuels,
      );
      expectUnavailable(statistics);
    });

    test('Jednorodny odcinek LPG jest poprawny', () {
      final statistics = FuelStatistics([
        record(fuel: FuelType.lpg),
        record(day: 2, odometer: 10500, ml: 30000, fuel: FuelType.lpg),
      ]);
      expect(statistics.measuredFuelTypes, {FuelType.lpg});
      expectRatio(statistics.averageConsumptionLitersPer100Km, 6);
    });

    test('Oddzielne poprawne odcinki różnych paliw nie tworzą wspólnego mylącego wskaźnika', () {
      final statistics = FuelStatistics([
        record(),
        record(day: 2, odometer: 10500, ml: 40000),
        record(day: 3, odometer: 11000, fuel: FuelType.lpg),
        record(day: 4, odometer: 11500, ml: 30000, fuel: FuelType.lpg),
      ]);
      expect(statistics.usableIntervals, hasLength(2));
      expectRatio(
        statistics.usableIntervals.first.consumptionLitersPer100Km,
        8,
      );
      expectRatio(statistics.usableIntervals.last.consumptionLitersPer100Km, 6);
      expect(statistics.measuredFuelTypes, {FuelType.petrol, FuelType.lpg});
      expect(statistics.averageConsumptionLitersPer100Km, isNull);
      expectRatio(statistics.estimatedCostGroszPer100Km, 4200);
    });
  });

  group('Ponowne obliczanie po CRUD', () {
    test('Edycja daty zmienia kolejność pomiaru i może unieważnić odcinek', () {
      final start = record(day: 2, id: 1);
      final end = record(day: 3, id: 2, odometer: 10500, ml: 40000);
      expectRatio(
        FuelStatistics([start, end]).averageConsumptionLitersPer100Km,
        8,
      );
      final edited = record(day: 1, id: 2, odometer: 10500, ml: 40000);
      final updated = FuelStatistics([start, edited]);
      expect(updated.intervals.single.start.id, 2);
      expect(
        updated.intervals.single.exclusion,
        MeasurementExclusion.nonPositiveDistance,
      );
      expectUnavailable(updated);
    });

    test(
      'Edycja litrów i ceny z zachowaniem ID zmienia wynik nowej migawki',
      () {
        final start = record(id: 1);
        final oldEnd = record(
          day: 2,
          id: 2,
          odometer: 10500,
          ml: 40000,
          price: 600,
        );
        final oldStatistics = FuelStatistics([start, oldEnd]);
        final edited = record(
          day: 2,
          id: 2,
          odometer: 10500,
          ml: 30000,
          price: 700,
        );
        final updated = FuelStatistics([start, edited]);
        expectRatio(oldStatistics.averageConsumptionLitersPer100Km, 8);
        expectRatio(updated.averageConsumptionLitersPer100Km, 6);
        expectRatio(updated.estimatedCostGroszPer100Km, 4200);
        expect(updated.intervals.single.end.id, 2);
        expect(updated.totals.count, 2);
      },
    );

    test('Zmiana pełnego na częściowe łączy odcinki bez podwójnego liczenia paliwa', () {
      final statistics = FuelStatistics([
        record(),
        record(day: 2, odometer: 10500, ml: 40000, full: false),
        record(day: 3, odometer: 12000, ml: 90000),
      ]);
      expect(statistics.usableIntervals, hasLength(1));
      expectRatio(statistics.averageConsumptionLitersPer100Km, 13, 2);
      expect(statistics.measuredVolumeMl, BigInt.from(130000));
    });

    test(
      'Usuwanie częściowego lub pełnego zmienia granice i dostępność pomiaru',
      () {
        final start = record();
        final partial = record(day: 2, odometer: 10200, ml: 15000, full: false);
        final end = record(day: 3, odometer: 10500, ml: 25000);
        expectRatio(
          FuelStatistics([start, partial, end])
              .averageConsumptionLitersPer100Km,
          8,
        );
        expectRatio(
          FuelStatistics([start, end]).averageConsumptionLitersPer100Km,
          5,
        );
        expectUnavailable(FuelStatistics([partial, end]));
        expectUnavailable(FuelStatistics([start, partial]));
        expectUnavailable(FuelStatistics([]));
      },
    );

    test('Usunięcie środkowego pełnego od nowa wyznacza odcinek z pozostałych rekordów', () {
      final start = record();
      final middle = record(day: 2, odometer: 10500, ml: 40000);
      final end = record(day: 3, odometer: 12000, ml: 90000);
      expectRatio(
        FuelStatistics([start, middle, end]).averageConsumptionLitersPer100Km,
        13,
        2,
      );
      final afterDeletion = FuelStatistics([start, end]);
      expect(afterDeletion.usableIntervals, hasLength(1));
      expectRatio(afterDeletion.averageConsumptionLitersPer100Km, 9, 2);
    });
  });
}
