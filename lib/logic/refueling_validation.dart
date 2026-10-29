import '../models/refueling.dart';

class RefuelingValidationException implements Exception {
  const RefuelingValidationException(this.message);
  final String message;
}

class MissingRefuelingException implements Exception {
  const MissingRefuelingException();
  String get message => 'Ten wpis już nie istnieje. Wróć do historii tankowań.';
}

class RefuelingValidation {
  /// Porównuje momenty UTC. Wpis edytowany oraz wpisy o dokładnie tym samym
  /// momencie nie wyznaczają kolejności przebiegu. Równe przebiegi są dozwolone.
  static void chronology(Refueling candidate, Iterable<Refueling> entries) {
    for (final other in entries) {
      if (candidate.id != null && candidate.id == other.id) continue;
      if (other.refueledAtUtc.isBefore(candidate.refueledAtUtc) &&
          other.odometerKm > candidate.odometerKm) {
        throw const RefuelingValidationException(
          'Przebieg nie może być mniejszy niż przy wcześniejszym tankowaniu.',
        );
      }
      if (other.refueledAtUtc.isAfter(candidate.refueledAtUtc) &&
          other.odometerKm < candidate.odometerKm) {
        throw const RefuelingValidationException(
          'Przebieg nie może być większy niż przy późniejszym tankowaniu.',
        );
      }
    }
  }
}
