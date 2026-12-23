import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../data/history_repository.dart';
import '../domain/app_settings.dart';
import '../domain/assistant_signals.dart';
import '../domain/completed_workout.dart';
import '../domain/formatting.dart';
import '../domain/language.dart';
import '../domain/progress.dart';
import 'results_outbox.dart';
import 'settings_controller.dart';
import 'theme.dart';
import 'widgets/async_content.dart';
import 'widgets/completed_workout_details.dart';
import 'widgets/heart_rate_sheet.dart';
import 'widgets/note_dialog.dart';
import 'widgets/signal_card.dart';
import 'widgets/tile_description.dart';
import 'widgets/week_ready_card.dart';
import 'widgets/workout_comment.dart';

/// Podsumowanie po treningu. Zapisuje go do historii i pozwala ponowić zapis,
/// gdy się nie powiedzie, żeby wyniki nie przepadły.
///
/// Od razu można dopisać komentarz i dołączyć tętno z zegarka, a po ostatnim
/// treningu tygodnia wysłać wyniki trenerowi. Niżej są sygnały asystenta,
/// jeśli plan i ustawienia na nie pozwalają.
class SummaryScreen extends StatefulWidget {
  const SummaryScreen({
    super.key,
    required this.workout,
    required this.history,
    this.assistantEnabled = true,
    this.endsSession = true,
  });

  final CompletedWorkout workout;
  final HistoryRepository history;

  /// Czy plan pozwala asystentowi podpowiadać zmiany; bez tego nie ma
  /// sygnałów.
  final bool assistantEnabled;

  /// Czy to koniec treningu w toku, którego zapis już nie jest potrzebny.
  /// Trening z zegarka niczego nie kończy.
  final bool endsSession;

  @override
  State<SummaryScreen> createState() => _SummaryScreenState();
}

class _SummaryScreenState extends State<SummaryScreen> {
  /// Zapisany trening, także z dopisanym komentarzem i tętnem.
  late CompletedWorkout _workout = widget.workout;

  bool get _isFromTrainer => _workout.origin?.isFromTrainer ?? false;

  Future<void> _edit(
    Future<CompletedWorkout?> Function(
      BuildContext context,
      CompletedWorkout workout,
      HistoryRepository history,
    )
    change,
  ) async {
    final changed = await change(context, _workout, widget.history);
    if (changed != null && mounted) setState(() => _workout = changed);
  }

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.maybeOf(context)?.current;
    return AsyncContent<List<AssistantSignal>>(
      // Trening w toku znika dopiero po udanym zapisie do historii.
      load: () async {
        await widget.history.add(widget.workout);
        if (widget.endsSession) await widget.history.discardUnfinished();
        return _signals(settings);
      },
      frame: (status) => Scaffold(body: SafeArea(child: status)),
      builder: (context, signals) => Scaffold(
        body: SafeArea(bottom: false, child: _results(context, signals)),
        // Na pasku, a nie w treści, żeby komunikaty nie zasłaniały przycisku.
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.all(screenPadding),
          child: FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            style: FilledButton.styleFrom(minimumSize: const Size(64, 58)),
            child: Text(tr('Wróć do treningów', 'Back to workouts')),
          ),
        ),
      ),
    );
  }

  /// Sygnały po zapisie. Trening jest już w historii, więc błąd odczytu
  /// tylko je ukrywa.
  Future<List<AssistantSignal>> _signals(AppSettings? settings) async {
    if (settings == null ||
        !settings.showsSignals ||
        !widget.assistantEnabled) {
      return const [];
    }
    try {
      final all = TrainingHistory(await widget.history.loadAll());
      return SignalFinder(
        reserveCorrection: settings.reserveCorrection,
        reader: _isFromTrainer ? SignalReader.client : SignalReader.athlete,
      ).after(widget.workout, all);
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
            '${_workout.workoutName} · zapisano w historii',
            '${_workout.workoutName} · saved in history',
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
            if (_workout.totalSets > 0)
              Expanded(
                child: _Figure('${_workout.totalSets}', tr('Serie', 'Sets')),
              ),
            Expanded(
              child: _Figure(
                formatDuration(_workout.duration),
                tr('Czas', 'Time'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Card(
          child: WorkoutComment(
            _workout.comment,
            hint: _isFromTrainer
                ? tr(
                    'Trener zobaczy go w podsumowaniu tygodnia.',
                    'Your coach will see it in the weekly summary.',
                  )
                : null,
            onEdit: () => _edit(editWorkoutComment),
          ),
        ),
        if (_workout.endurance.isNotEmpty) ...[
          const SizedBox(height: 10),
          Card(
            child: _HeartRateTile(
              isAttached: _workout.heartRate != null,
              onTap: () => _edit(editWorkoutHeartRate),
            ),
          ),
        ],
        if (OutboxScope.maybeOf(context) case final outbox? when _isFromTrainer)
          WeekReadyCards(
            outbox: outbox,
            now: clock.now(),
            planId: _workout.origin!.planId,
            padding: const EdgeInsets.only(top: 10),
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
            child: CompletedWorkoutDetails(_workout),
          ),
        ),
      ],
    );
  }
}

/// Zachęta do dołączenia pliku. Zegarek zwykle wysyła trening dopiero po
/// chwili, więc mówi też, gdzie zrobić to później.
class _HeartRateTile extends StatelessWidget {
  const _HeartRateTile({required this.isAttached, required this.onTap});

  final bool isAttached;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: const Icon(Icons.monitor_heart_outlined),
    title: Text(
      isAttached
          ? tr('Tętno dołączone', 'Heart rate attached')
          : tr('Dołącz tętno z zegarka', 'Attach heart rate from a watch'),
    ),
    subtitle: TileDescription(
      isAttached
          ? tr(
              'Wykres jest niżej, przy protokole. Dotknij, żeby zmienić plik.',
              'The chart is below, next to the protocol. Tap to change the '
                  'file.',
            )
          : tr(
              'Plik .fit, np. z Garmin Connect. Możesz to zrobić też później, '
                  'w zakładce Postępy.',
              'A .fit file, e.g. from Garmin Connect. You can also do it '
                  'later, in the Progress tab.',
            ),
    ),
    onTap: onTap,
  );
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
