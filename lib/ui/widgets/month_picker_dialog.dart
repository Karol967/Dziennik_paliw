// tutaj użytkownik wybiera rok i miesiąc dla statystyk

import 'package:flutter/material.dart';

class MonthPickerDialog extends StatefulWidget {
  const MonthPickerDialog({required this.initialMonth, super.key});

  final DateTime initialMonth;

  @override
  State<MonthPickerDialog> createState() => _MonthPickerDialogState();
}

class _MonthPickerDialogState extends State<MonthPickerDialog> {
  static const _months = [
    'Styczeń',
    'Luty',
    'Marzec',
    'Kwiecień',
    'Maj',
    'Czerwiec',
    'Lipiec',
    'Sierpień',
    'Wrzesień',
    'Październik',
    'Listopad',
    'Grudzień',
  ];

  // wybór w oknie jest osobny od aktualnego miesiąca na ekranie
  late int _year;
  late int _month;

  // ustawia miesiąc i rok od których zaczyna okno
  @override
  void initState() {
    super.initState();
    // na początku okno pokazuje dotychczasowy wybór
    _year = widget.initialMonth.year;
    _month = widget.initialMonth.month;
  }

  // pokazuje wybór miesiąca i przyciski do zmiany roku
  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('Wybierz miesiąc'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // strzałki zmieniają tylko rok
            Row(
              children: [
                IconButton(
                  tooltip: 'Poprzedni rok',
                  onPressed: () => setState(() => _year--),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Expanded(
                  child: Text(
                    '$_year',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: 'Następny rok',
                  onPressed: () => setState(() => _year++),
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var index = 0; index < _months.length; index++)
                  ChoiceChip(
                    label: Text(_months[index]),
                    // miesiące w kalendarzu liczymy od jedynki a listę od zera
                    selected: _month == index + 1,
                    onSelected: (_) => setState(() => _month = index + 1),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          // anulowanie zamyka okno bez zwracania wyboru
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Anuluj'),
        ),
        FilledButton(
          // przy potwierdzeniu zwracamy pierwszy dzień wybranego miesiąca
          onPressed: () => Navigator.of(context).pop(DateTime(_year, _month)),
          child: const Text('Wybierz'),
        ),
      ],
    );
  }
}
