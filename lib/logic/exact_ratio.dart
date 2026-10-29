/// Dokładny, nieujemny ułamek. Nie konwertuje wartości na double.
class ExactRatio {
  factory ExactRatio(BigInt numerator, BigInt denominator) {
    if (numerator.isNegative || denominator <= BigInt.zero) {
      throw ArgumentError('Wymagany nieujemny licznik i dodatni mianownik.');
    }
    final divisor = numerator.gcd(denominator);
    return ExactRatio._(numerator ~/ divisor, denominator ~/ divisor);
  }

  const ExactRatio._(this.numerator, this.denominator);

  final BigInt numerator;
  final BigInt denominator;

  /// Zwraca liczbę całkowitą przeskalowaną o 10^decimalPlaces.
  /// Połowa najmniejszej jednostki zaokrąglana jest w górę.
  BigInt roundHalfUp({int decimalPlaces = 0}) {
    if (decimalPlaces < 0) {
      throw ArgumentError.value(decimalPlaces, 'decimalPlaces');
    }
    final scaled = numerator * BigInt.from(10).pow(decimalPlaces);
    final whole = scaled ~/ denominator;
    final remainder = scaled.remainder(denominator);
    return whole +
        (remainder * BigInt.two >= denominator ? BigInt.one : BigInt.zero);
  }
}
