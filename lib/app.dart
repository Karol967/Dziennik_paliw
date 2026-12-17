// tutaj ustawiamy język i wygląd całej aplikacji

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'ui/screens/home_shell.dart';
import 'ui/theme/app_theme.dart';
import 'ui/controllers/refueling_controller.dart';

// to wspólna oprawa aplikacji dla ekranu logowania i dziennika
class FuelTrackApp extends StatelessWidget {
  const FuelTrackApp({this.controller, this.home, super.key});

  // kontroler można przekazać jeśli ma już obsługiwać dziennik
  final RefuelingController? controller;
  // tu można wskazać konkretny ekran na start
  final Widget? home;

  // ustawia polski język i jasny motyw oraz otwiera przekazany ekran
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      // nazwa aplikacji przekazywana flutterowi
      title: 'FuelTrack',
      // chowamy napis debug w rogu ekranu
      debugShowCheckedModeBanner: false,
      // ustawiamy polski język interfejsu
      locale: const Locale('pl', 'PL'),
      // polski jest jedynym językiem na liście aplikacji
      supportedLocales: const [Locale('pl', 'PL')],
      // dzięki temu wbudowane widoki jak kalendarz też są po polsku
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      // każdy ekran korzysta z tego samego jasnego motywu
      theme: AppTheme.light,
      // gdy nie podano ekranu startowego otwieramy główny widok dziennika
      home: home ?? HomeShell(controller: controller),
    );
  }
}
