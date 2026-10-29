enum FuelType {
  petrol('petrol'),
  diesel('diesel'),
  lpg('lpg');

  const FuelType(this.code);

  /// Stabilny identyfikator, niezależny od kolejności enum i języka interfejsu.
  final String code;

  static FuelType fromCode(String code) => switch (code) {
    'petrol' => petrol,
    'diesel' => diesel,
    'lpg' => lpg,
    _ => throw FormatException('Nieznany rodzaj paliwa: $code'),
  };
}
