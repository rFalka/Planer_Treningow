import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';

/// Skąd wziąć plik .fit, krok po kroku.
///
/// Aplikacja Garmin Connect na telefonie nie daje oryginalnego pliku, więc
/// trzeba wejść na stronę.
class FitFileSteps extends StatelessWidget {
  const FitFileSteps({super.key});

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyLarge;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        for (final (index, step) in _steps.indexed)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              Text(
                '${index + 1}.',
                // Równe cyfry, żeby kroki zaczynały się w jednej linii.
                style: style?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Expanded(child: Text(step, style: style)),
            ],
          ),
      ],
    );
  }

  static List<String> get _steps => [
    tr(
      'Otwórz connect.garmin.com w przeglądarce, na telefonie albo '
          'komputerze. Sama aplikacja Garmin Connect nie daje tego pliku.',
      'Open connect.garmin.com in a browser, on a phone or a computer. The '
          'Garmin Connect app itself does not give you this file.',
    ),
    tr(
      'Wejdź w ten trening i z jego menu wyeksportuj oryginalny plik.',
      'Open this workout and export the original file from its menu.',
    ),
    tr(
      'Wróć tutaj i wybierz pobrany plik. Archiwum ZIP nie trzeba '
          'rozpakowywać.',
      'Come back here and choose the downloaded file. There is no need to '
          'unpack a ZIP archive.',
    ),
  ];

  /// Czy zadziała zegarek innej firmy.
  static String get otherWatches => tr(
    'Pliki .fit z innych zegarków też działają.',
    '.fit files from other watches work too.',
  );
}
