// tutaj mamy rodzaje paliwa i kody używane przy zapisie do bazy

// te trzy wartości odpowiadają paliwom obsługiwanym przez aplikację
enum FuelType {
  petrol('petrol'),
  diesel('diesel'),
  lpg('lpg');

  const FuelType(this.code);

  /// kod paliwa w bazie jest stały
  final String code;

  // odczytuje rodzaj paliwa z kodu zapisanego w bazie
  static FuelType fromCode(String code) => switch (code) {
    'petrol' => petrol,
    'diesel' => diesel,
    'lpg' => lpg,
    // obcy kod w bazie oznacza niepoprawne dane wpisu
    _ => throw FormatException('Nieznany rodzaj paliwa: $code'),
  };
}
