// tutaj sprawdzamy czy przebieg pasuje do dat pozostałych tankowań

import '../models/refueling.dart';

// ten błąd trafia przy zapisie do pola przebiegu
class RefuelingValidationException implements Exception {
  const RefuelingValidationException(this.message);
  final String message;
}

// ten błąd mówi że edytowany lub usuwany wpis już zniknął
class MissingRefuelingException implements Exception {
  const MissingRefuelingException();
  String get message => 'Ten wpis już nie istnieje. Wróć do historii tankowań.';
}

class RefuelingValidation {
  /// kolejność ustalamy po czasie utc i pomijamy edytowany wpis oraz wpisy z tym samym czasem
  /// sprawdza czy przebieg rośnie albo zostaje taki sam w miarę upływu czasu
  static void chronology(Refueling candidate, Iterable<Refueling> entries) {
    for (final other in entries) {
      // przy edycji pomijamy starą wersję tego samego wpisu
      if (candidate.id != null && candidate.id == other.id) continue;
      // wcześniejsze tankowanie może mieć co najwyżej taki sam przebieg
      if (other.refueledAtUtc.isBefore(candidate.refueledAtUtc) &&
          other.odometerKm > candidate.odometerKm) {
        throw const RefuelingValidationException(
          'Przebieg nie może być mniejszy niż przy wcześniejszym tankowaniu.',
        );
      }
      // późniejsze tankowanie musi mieć taki sam albo większy przebieg
      if (other.refueledAtUtc.isAfter(candidate.refueledAtUtc) &&
          other.odometerKm < candidate.odometerKm) {
        throw const RefuelingValidationException(
          'Przebieg nie może być większy niż przy późniejszym tankowaniu.',
        );
      }
    }
  }
}
