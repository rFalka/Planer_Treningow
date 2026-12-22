import 'package:material_ui/material_ui.dart';

import '../data/history_repository.dart';
import '../domain/app_settings.dart';
import '../domain/assistant_signals.dart';
import '../domain/completed_workout.dart';
import '../domain/formatting.dart';
import '../domain/language.dart';
import '../domain/progress.dart';
import 'settings_controller.dart';
import 'theme.dart';
import 'widgets/async_content.dart';
import 'widgets/completed_workout_details.dart';
import 'widgets/signal_card.dart';

/// Podsumowanie po treningu. Zapisuje go do historii i pozwala ponowić zapis,
/// gdy się nie powiedzie, żeby wyniki nie przepadły. Pod wynikami są sygnały
/// asystenta, jeśli plan i ustawienia na nie pozwalają.
class SummaryScreen extends StatelessWidget {
  const SummaryScreen({
    super.key,
    required this.workout,
    required this.history,
    this.assistantEnabled = true,
    this.fromTrainer = false,
  });

  final CompletedWorkout workout;
  final HistoryRepository history;

  /// Czy plan pozwala asystentowi podpowiadać zmiany; bez tego nie ma
  /// sygnałów.
  final bool assistantEnabled;

  /// Plan od trenera: sygnały są do omówienia z trenerem.
  final bool fromTrainer;

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.maybeOf(context)?.current;
    return Scaffold(
      body: SafeArea(
        child: AsyncContent<List<AssistantSignal>>(
          // Trening w toku znika dopiero po udanym zapisie do historii.
          load: () async {
            await history.add(workout);
            await history.discardUnfinished();
            return _signals(settings);
          },
          builder: (context, signals) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _results(context, signals)),
              Padding(
                padding: const EdgeInsets.all(screenPadding),
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(64, 58),
                  ),
                  child: Text(tr('Wróć do treningów', 'Back to workouts')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Sygnały po zapisie. Trening jest już w historii, więc błąd odczytu
  /// tylko je ukrywa.
  Future<List<AssistantSignal>> _signals(AppSettings? settings) async {
    if (settings == null || !settings.showsSignals || !assistantEnabled) {
      return const [];
    }
    try {
      final all = TrainingHistory(await history.loadAll());
      return SignalFinder(
        reserveCorrection: settings.reserveCorrection,
        fromTrainer: fromTrainer,
      ).after(workout, all);
    } on Exception {
      return const [];
    }
  }

  Widget _results(BuildContext context, List<AssistantSignal> signals) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(screenPadding, 32, screenPadding, 8),
      children: [
        Icon(Icons.check_circle_rounded, size: 72, color: colors.primary),
        const SizedBox(height: 16),
        Text(
          tr('Trening ukończony', 'Workout complete'),
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineMedium,
        ),
        const SizedBox(height: 4),
        Text(
          tr(
            '${workout.workoutName} · zapisano w historii',
            '${workout.workoutName} · saved in history',
          ),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 24),
        Row(
          spacing: 10,
          children: [
            Expanded(
              child: _Figure('${workout.totalSets}', tr('Serie', 'Sets')),
            ),
            Expanded(
              child: _Figure(
                formatDuration(workout.duration),
                tr('Czas', 'Time'),
              ),
            ),
          ],
        ),
        for (final kind in SignalKind.values)
          if ([
                for (final signal in signals)
                  if (signal.kind == kind) signal,
              ]
              case final ofKind when ofKind.isNotEmpty) ...[
            const SizedBox(height: 10),
            SignalCard(ofKind),
          ],
        if (signals.any((signal) => signal.suggestsLighterWeek)) ...[
          const SizedBox(height: 10),
          const LighterWeekAction(),
        ],
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: CompletedWorkoutDetails(workout),
          ),
        ),
      ],
    );
  }
}

/// Jedna duża liczba z podpisem.
class _Figure extends StatelessWidget {
  const _Figure(this.value, this.label);

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          spacing: 4,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value, style: theme.textTheme.displaySmall),
            ),
            Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
