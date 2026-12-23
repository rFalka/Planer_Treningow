import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../data/history_repository.dart';
import '../domain/app_settings.dart';
import '../domain/completed_workout.dart';
import '../domain/endurance_progress.dart';
import '../domain/endurance_result.dart';
import '../domain/errors.dart';
import '../domain/exercise.dart';
import '../domain/heart_rate_analysis.dart';
import '../domain/language.dart';
import '../domain/progress.dart';
import '../domain/training_plan.dart';
import '../domain/watch_workout.dart';
import '../domain/workout.dart';
import 'editor/form_bar.dart';
import 'formatting.dart';
import 'settings_controller.dart';
import 'summary_screen.dart';
import 'theme.dart';
import 'widgets/circle_button.dart';
import 'widgets/endurance_result_form.dart';
import 'widgets/heart_rate_summary.dart';
import 'widgets/protocol_overview.dart';
import 'widgets/section_card.dart';
import 'widgets/watch_file_sheet.dart';

/// Trening z planu zrobiony samym zegarkiem: sprawdza się, czy protokół leży
/// na wykresie tam, gdzie trzeba, wpisuje wynik i zapisuje do historii.
class WatchWorkoutScreen extends StatefulWidget {
  const WatchWorkoutScreen({
    super.key,
    required this.watched,
    required this.history,
    this.past = const [],
  });

  final WatchWorkout watched;
  final HistoryRepository history;

  /// Wcześniejsze treningi: do podpowiedzi wyniku i do sprawdzenia, czy
  /// reszta tego treningu jest już w historii.
  final List<CompletedWorkout> past;

  /// Pyta o plik i otwiera ekran; rezygnacja nic nie zmienia.
  static Future<void> open(
    BuildContext context, {
    required TrainingPlan plan,
    required Workout workout,
    required HistoryRepository history,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final settings = SettingsScope.read(context) ?? const AppSettings();
    try {
      final recording = await askForWatchFile(context);
      if (recording == null) return;
      final past = await history.loadAll();
      final watched = WatchWorkout.of(
        recording,
        plan: plan,
        workout: workout,
        settings: settings,
        comeback: TrainingHistory(past).comebackAt(recording.start),
      );
      if (!context.mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => WatchWorkoutScreen(
            watched: watched,
            history: history,
            past: past,
          ),
        ),
      );
    } on AppException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  @override
  State<WatchWorkoutScreen> createState() => _WatchWorkoutScreenState();
}

class _WatchWorkoutScreenState extends State<WatchWorkoutScreen> {
  final _form = GlobalKey<EnduranceResultFormState>();
  late EnduranceExercise _exercise = _watched.protocols.first;

  /// Miejsce protokołu w zapisie; `null`, gdy nie da się go położyć i wtedy
  /// [_error] mówi dlaczego.
  WatchRun? _run;
  String? _error;

  WatchWorkout get _watched => widget.watched;

  static const _step = Duration(seconds: 5);

  @override
  void initState() {
    super.initState();
    _place();
  }

  void _place() {
    try {
      _run = _watched.find(_exercise);
      _error = null;
    } on AppException catch (error) {
      _run = null;
      _error = error.message;
    }
  }

  void _choose(EnduranceExercise exercise) => setState(() {
    _exercise = exercise;
    _place();
  });

  void _shift(Duration change) =>
      setState(() => _run = _run!.shiftedBy(change));

  Future<void> _save(EnduranceResult result) async {
    final CompletedWorkout completed;
    try {
      completed = _watched.completed(
        _exercise,
        result,
        addedAt: clock.now(),
        history: widget.past,
      );
    } on AppException catch (error) {
      setState(() => _error = error.message);
      return;
    }
    await Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => SummaryScreen(
          workout: completed,
          history: widget.history,
          assistantEnabled: false,
          endsSession: false,
        ),
      ),
      (route) => route.isFirst,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final run = _run;
    return Scaffold(
      appBar: FormBar(
        title: tr('Trening z zegarka', 'Workout from a watch'),
        onClose: () => Navigator.of(context).pop(),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(screenPadding, 8, screenPadding, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            _heading(theme),
            if (_watched.protocols.length > 1)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final exercise in _watched.protocols)
                    ChoiceChip(
                      label: Text(exercise.name),
                      selected: exercise == _exercise,
                      onSelected: (_) => _choose(exercise),
                    ),
                ],
              ),
            if (_error case final error?)
              Text(error, style: TextStyle(color: theme.colorScheme.error)),
            if (run != null) ...[
              _placement(theme, run),
              EnduranceResultForm(
                key: _form,
                exercise: _exercise,
                run: run.run,
                previous: EnduranceHistory(widget.past)
                    .previousFor(_exercise)
                    ?.result,
                machine: SettingsScope.maybeOf(context)?.current.stairMachine,
                onSave: _save,
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: run == null
          ? null
          : SafeArea(
              minimum: const EdgeInsets.all(screenPadding),
              child: FilledButton.icon(
                onPressed: () => _form.currentState?.save(),
                style: FilledButton.styleFrom(minimumSize: const Size(64, 58)),
                icon: const Icon(Icons.check_rounded),
                label: Text(tr('Zapisz w historii', 'Save to history')),
              ),
            ),
    );
  }

  Widget _heading(ThemeData theme) {
    final recording = _watched.recording;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Text(
            _exercise.equipmentLabel,
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.tertiary,
            ),
          ),
          Text(_exercise.name, style: theme.textTheme.headlineMedium),
          Text(
            '${formatDateTime(recording.start.toLocal())} · '
            '${formatClock(recording.length)}',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  /// Wykres z odcinkami planu, które można przesunąć.
  Widget _placement(ThemeData theme, WatchRun run) {
    final result = run.run;
    final analysis = HeartRateAnalysis.of(
      EnduranceEntry(
        date: result.startedAt,
        exercise: _exercise,
        result: EnduranceResult(startedAt: result.startedAt, laps: result.laps),
        heartRate: _watched.recording.heartRate,
      ),
      zones: SettingsScope.maybeOf(context)?.current.heartRateZones,
    );
    final (:done, :planned) = run.coverage;
    return SectionCard(
      title: tr('Protokół w zapisie', 'The protocol in the recording'),
      children: [
        Text(_exercise.goal, style: theme.textTheme.bodyMedium),
        if (analysis != null)
          HeartRateSummary(analysis)
        else
          ProtocolOverview(_exercise.protocol),
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: Text(
                tr(
                  'Pierwszy wysiłek od ${formatClock(run.firstWorkAt)} zapisu.',
                  'First work interval from ${formatClock(run.firstWorkAt)} '
                      'of the recording.',
                ),
                style: theme.textTheme.bodyMedium,
              ),
            ),
            CircleButton(
              icon: Icons.remove_rounded,
              tooltip: tr('Przesuń o 5 s wcześniej', 'Move 5 s earlier'),
              background: theme.colorScheme.surfaceContainerHighest,
              onPressed: () => _shift(-_step),
            ),
            CircleButton(
              icon: Icons.add_rounded,
              tooltip: tr('Przesuń o 5 s później', 'Move 5 s later'),
              background: theme.colorScheme.surfaceContainerHighest,
              onPressed: () => _shift(_step),
            ),
          ],
        ),
        for (final warning in [
          if (done < planned)
            tr(
              'Zapis obejmuje $done z $planned odcinków planu, więc zapisze się '
                  'tylko to, co widać.',
              'The recording covers $done of $planned planned intervals, so '
                  'only those will be saved.',
            ),
          if (!run.isClear)
            tr(
              'Protokół słabo pasuje do wykresu. Sprawdź, czy to plik z tego '
                  'treningu.',
              'The protocol does not fit the chart well. Check that this is '
                  'the file from this workout.',
            ),
        ])
          Text(
            warning,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}
