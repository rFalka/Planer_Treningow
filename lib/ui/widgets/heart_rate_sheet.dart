import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/fit_reader.dart';
import '../../data/history_repository.dart';
import '../../domain/completed_workout.dart';
import '../../domain/errors.dart';
import '../../domain/heart_rate_track.dart';
import '../../domain/language.dart';
import '../file_exchange.dart';
import '../formatting.dart';
import '../settings_controller.dart';
import '../theme.dart';
import 'fit_file_steps.dart';

/// Pyta o plik .fit z zegarka i dołącza z niego tętno do treningu albo je
/// usuwa. Zwraca zmieniony trening albo `null`, gdy nic się nie zmieniło.
Future<CompletedWorkout?> editWorkoutHeartRate(
  BuildContext context,
  CompletedWorkout workout,
  HistoryRepository history,
) => showModalBottomSheet<CompletedWorkout>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (_) => _HeartRateSheet(workout: workout, history: history),
);

class _HeartRateSheet extends StatefulWidget {
  const _HeartRateSheet({required this.workout, required this.history});

  final CompletedWorkout workout;
  final HistoryRepository history;

  @override
  State<_HeartRateSheet> createState() => _HeartRateSheetState();
}

class _HeartRateSheetState extends State<_HeartRateSheet> {
  String? _error;

  Future<void> _attach() async {
    final files = FilesScope.of(context);
    setState(() => _error = null);
    try {
      final bytes = await files.open(
        title: tr('Wybierz plik .fit', 'Choose a .fit file'),
      );
      if (bytes == null) return;
      await _save(
        _fitted(
          HeartRateTrack.fromSamples(
            readHeartRate(bytes),
            addedAt: clock.now(),
          ),
        ),
      );
    } on AppException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  /// Część zapisu z czasu treningu.
  HeartRateTrack _fitted(HeartRateTrack track) {
    final fitted = widget.workout.heartRateFrom(track);
    if (fitted != null) return fitted;
    final measured = formatDateTime(track.start.toLocal());
    final trained = formatDateTime(widget.workout.endurance.first.startedAt);
    throw ValidationException(
      tr(
        'Ten plik jest z innej pory: zaczyna się $measured, a protokół '
            '$trained. Wybierz plik z tego treningu.',
        'This file is from another time: it starts $measured and the protocol '
            '$trained. Choose the file from this workout.',
      ),
    );
  }

  Future<void> _remove() async {
    try {
      await _save(null);
    } on AppException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  Future<void> _save(HeartRateTrack? track) async {
    final messenger = ScaffoldMessenger.of(context);
    final wasSent =
        SettingsScope.read(context)?.resultSharing.wasSent(widget.workout) ??
        false;
    final changed = widget.workout.withHeartRate(track);
    await widget.history.add(changed);
    if (track != null && wasSent) {
      // Bez tego przypomnienie o wysłanym już tygodniu byłoby niezrozumiałe.
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            tr(
              'Trener ma już ten tydzień. Wyślij go jeszcze raz, żeby zobaczył '
                  'tętno.',
              'Your coach already has this week. Send it again so that they '
                  'can see the heart rate.',
            ),
          ),
        ),
      );
    }
    if (mounted) Navigator.of(context).pop(changed);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final hasTrack = widget.workout.heartRate != null;
    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(screenPadding, 0, screenPadding, 16),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Text(
              tr('Tętno z zegarka', 'Heart rate from a watch'),
              style: theme.textTheme.headlineSmall,
            ),
            const FitFileSteps(),
            Text(
              [
                FitFileSteps.otherWatches,
                if (widget.workout.origin?.isFromTrainer ?? false)
                  tr(
                    'Trener zobaczy tętno po wysłaniu wyników tygodnia.',
                    'Your coach will see the heart rate once you send the '
                        'results of the week.',
                  ),
              ].join(' '),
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
              onPressed: _attach,
              icon: const Icon(Icons.file_open_outlined),
              label: Text(
                hasTrack
                    ? tr('Wybierz inny plik', 'Choose another file')
                    : tr('Wybierz plik', 'Choose a file'),
              ),
            ),
            if (hasTrack)
              TextButton(
                onPressed: _remove,
                style: TextButton.styleFrom(foregroundColor: colors.error),
                child: Text(tr('Usuń tętno', 'Remove the heart rate')),
              ),
          ],
        ),
      ),
    );
  }
}
