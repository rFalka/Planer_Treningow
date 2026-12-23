import 'package:material_ui/material_ui.dart';

import '../../domain/errors.dart';
import '../../domain/language.dart';
import '../../domain/recording/recording.dart';
import '../recording/recording_picker.dart';
import '../theme.dart';
import 'fit_file_steps.dart';

/// Mówi, skąd wziąć plik z treningu zrobionego samym zegarkiem, i go wczytuje;
/// `null` oznacza rezygnację.
Future<Recording?> askForWatchFile(BuildContext context) =>
    showModalBottomSheet<Recording>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => const _WatchFileSheet(),
    );

class _WatchFileSheet extends StatefulWidget {
  const _WatchFileSheet();

  @override
  State<_WatchFileSheet> createState() => _WatchFileSheetState();
}

class _WatchFileSheetState extends State<_WatchFileSheet> {
  bool _isReading = false;
  String? _error;

  /// Plik wybiera się prosto z dotknięcia przycisku, bo przeglądarka otwiera
  /// okno plików tylko wtedy.
  Future<void> _choose() async {
    setState(() => _error = null);
    try {
      final recording = await pickRecording(
        context,
        onReading: (isReading) {
          if (mounted) setState(() => _isReading = isReading);
        },
      );
      if (recording != null && mounted) Navigator.of(context).pop(recording);
    } on AppException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(screenPadding, 0, screenPadding, 16),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Text(
              tr('Trening z zegarka', 'Workout from a watch'),
              style: theme.textTheme.headlineSmall,
            ),
            Text(
              tr(
                'Zrobiony bez aplikacji? Wczytaj plik .fit, a protokół z planu '
                    'sam znajdzie się na wykresie. Wynik trafi do historii.',
                'Done without the app? Open the .fit file and the protocol '
                    'from the plan will find its place on the chart. The '
                    'result goes to your history.',
              ),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const FitFileSteps(),
            Text(
              FitFileSteps.otherWatches,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            if (_error case final error?)
              Text(
                error,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.error,
                ),
              ),
            const SizedBox(height: 4),
            FilledButton.icon(
              onPressed: _isReading ? null : _choose,
              icon: const Icon(Icons.file_open_outlined),
              label: Text(
                _isReading
                    ? tr('Czytam plik…', 'Reading the file…')
                    : tr('Wybierz plik', 'Choose a file'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
