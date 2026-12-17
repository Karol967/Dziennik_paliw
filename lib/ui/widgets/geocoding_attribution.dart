// tutaj pokazujemy skąd pochodzą dane adresowe

import 'package:flutter/material.dart';

class GeocodingAttribution extends StatelessWidget {
  const GeocodingAttribution({super.key});
  @override
  Widget build(BuildContext context) => SelectableText(
    'Geokodowanie: Photon. Dane adresowe API: © OpenStreetMap contributors (ODbL).\nhttps://www.openstreetmap.org/copyright',
    style: Theme.of(context).textTheme.bodySmall,
  );
}
