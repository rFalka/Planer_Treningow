import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';
import '../theme.dart';

/// Zanim ktoś wybierze plik: co to jest i co się z plikiem stanie.
class RecordingStartView extends StatelessWidget {
  const RecordingStartView({
    super.key,
    required this.isReading,
    required this.error,
    required this.onOpen,
  });

  final bool isReading;
  final String? error;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(screenPadding, 8, screenPadding, 24),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 14,
              children: [
                Text(
                  tr(
                    'Wybierz plik z zegarka, a zobaczysz tętno, tempo, moc '
                        'i kadencję na wspólnym wykresie oraz interwały '
                        'policzone jeden po drugim. Z kilku plików naraz '
                        'wyjdzie seria: jak zmieniasz się z treningu na '
                        'trening.',
                    'Choose a file from a watch to see the heart rate, pace, '
                        'power and cadence on one time axis, and the intervals '
                        'worked out one by one. Several files at once make a '
                        'series: how you change from workout to workout.',
                  ),
                  style: theme.textTheme.bodyLarge,
                ),
                Text(
                  tr(
                    'Plik zostaje na tym urządzeniu i nigdzie się nie zapisuje. '
                        'Po zamknięciu narzędzia analiza znika.\n\n'
                        'Plik weźmiesz ze strony connect.garmin.com, nie '
                        'z aplikacji Garmina: wejdź w trening i z jego menu '
                        'wyeksportuj oryginalny plik. Może zostać w archiwum '
                        'ZIP.',
                    'The file stays on this device and is not saved anywhere. '
                        'The analysis disappears when you close the tool.\n\n'
                        'You get the file from connect.garmin.com, not from '
                        'the Garmin app: open the workout and export the '
                        'original file from its menu. It can stay in the ZIP '
                        'archive.',
                  ),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (error case final error?)
                  Text(
                    error,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                if (isReading)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(8),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else
                  FilledButton.icon(
                    onPressed: onOpen,
                    icon: const Icon(Icons.folder_open_rounded),
                    label: Text(tr('Wybierz plik .fit', 'Choose a .fit file')),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
