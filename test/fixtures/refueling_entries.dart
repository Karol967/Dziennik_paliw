import 'package:fueltrack/ui/view_data/refueling_view_data.dart';

// Przykłady służą wyłącznie testom interfejsu i nie są importowane przez aplikację.
final newestEntry = RefuelingViewData(
  dateTime: DateTime(2026, 10, 29, 13, 45),
  fuel: 'Benzyna',
  cost: '251,10',
  liters: '40,50',
  odometer: '125 000',
  pricePerLiter: '6,20',
  fullTank: true,
  station: 'Stacja Północna',
  note: 'Notatka do testu szczegółów.\nDruga linia notatki.',
  address: 'Warszawa, ulica Testowa 1',
  latitude: '52,2297',
  longitude: '21,0122',
);

final olderEntry = RefuelingViewData(
  dateTime: DateTime(2026, 10, 4, 8, 15),
  fuel: 'Diesel',
  cost: '120,00',
  liters: '20,00',
  odometer: '124 500',
  pricePerLiter: '6,00',
  fullTank: false,
);

final previousMonthEntry = RefuelingViewData(
  dateTime: DateTime(2026, 9, 20, 10, 0),
  fuel: 'LPG',
  cost: '90,00',
  liters: '30,00',
  odometer: '124 000',
  pricePerLiter: '3,00',
  fullTank: false,
  station: 'Stacja Zachodnia',
);
