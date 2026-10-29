enum FuelOption {
  gasoline('Benzyna'),
  diesel('Diesel'),
  lpg('LPG');

  const FuelOption(this.label);

  final String label;
}

/// Wartości początkowe formularza, bez zapisu i obliczeń biznesowych.
class RefuelingFormValues {
  const RefuelingFormValues({
    required this.dateTime,
    this.odometer = '',
    this.fuel = FuelOption.gasoline,
    this.liters = '',
    this.pricePerLiter = '',
    this.fullTank = false,
    this.station = '',
    this.note = '',
  });

  final DateTime dateTime;
  final String odometer;
  final FuelOption fuel;
  final String liters;
  final String pricePerLiter;
  final bool fullTank;
  final String station;
  final String note;
}
