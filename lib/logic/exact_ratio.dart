// tutaj zapisujemy wynik jako ułamek żeby zachować dokładność obliczeń

// licznik i mianownik trzymamy osobno żeby nie tracić dokładności przez zapis dziesiętny
class ExactRatio {
  // sprawdza podane liczby i skraca ułamek
  factory ExactRatio(BigInt numerator, BigInt denominator) {
    // dopuszczamy zero w liczniku i wymagamy dodatniego mianownika
    if (numerator.isNegative || denominator <= BigInt.zero) {
      throw ArgumentError('Wymagany nieujemny licznik i dodatni mianownik.');
    }
    // szukamy największej liczby przez którą można podzielić obie części
    final divisor = numerator.gcd(denominator);
    return ExactRatio._(numerator ~/ divisor, denominator ~/ divisor);
  }

  const ExactRatio._(this.numerator, this.denominator);

  final BigInt numerator;
  final BigInt denominator;

  /// zaokrągla w górę od połowy i zwraca cyfry bez przecinka
  BigInt roundHalfUp({int decimalPlaces = 0}) {
    // liczba miejsc po przecinku musi wynosić co najmniej zero
    if (decimalPlaces < 0) {
      throw ArgumentError.value(decimalPlaces, 'decimalPlaces');
    }
    // przesuwamy przecinek żeby rachunek wykonać na całych liczbach
    final scaled = numerator * BigInt.from(10).pow(decimalPlaces);
    // bierzemy pełną część z dzielenia
    final whole = scaled ~/ denominator;
    // reszta mówi jak blisko jesteśmy następnej liczby
    final remainder = scaled.remainder(denominator);
    // dodajemy jeden gdy reszta sięga przynajmniej połowy mianownika
    return whole +
        (remainder * BigInt.two >= denominator ? BigInt.one : BigInt.zero);
  }
}
