import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'ui/screens/home_shell.dart';
import 'ui/theme/app_theme.dart';
import 'ui/controllers/refueling_controller.dart';

class FuelTrackApp extends StatelessWidget {
  const FuelTrackApp({this.controller, this.home, super.key});

  final RefuelingController? controller;
  final Widget? home;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FuelTrack',
      debugShowCheckedModeBanner: false,
      locale: const Locale('pl', 'PL'),
      supportedLocales: const [Locale('pl', 'PL')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: AppTheme.light,
      home: home ?? HomeShell(controller: controller),
    );
  }
}
