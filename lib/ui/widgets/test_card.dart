import 'dart:async';

import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/history_repository.dart';
import '../../domain/app_settings.dart';
import '../../domain/language.dart';
import '../../domain/progress.dart';
import '../../domain/strength_test.dart';
import '../../domain/test_prediction.dart';
import '../../domain/training_plan.dart';
import '../formatting.dart';
import '../session_screen.dart';
import '../settings_controller.dart';

/// Najbliższy test planu: ile dni zostało, co robi taper, prognoza każdego
/// ćwiczenia i, od ostatnich dni przed testem, przycisk testu.
class TestCard extends StatefulWidget {
  const TestCard({
    super.key,
    required this.plan,
    required this.test,
    required this.history,
  });

  final TrainingPlan plan;
  final TestDay test;
  final HistoryRepository history;

  @override
  State<TestCard> createState() => _TestCardState();
}

class _TestCardState extends State<TestCard> {
  /// Historia do prognoz; `null`, dopóki się nie wczyta albo gdy się nie
  /// da. Karta działa i bez niej, tylko bez prognoz.
  TrainingHistory? _history;
  late final StreamSubscription<void> _changes;

  @override
  void initState() {
    super.initState();
    // Lista treningów zostaje pod ekranem treningu, więc po jego zapisaniu
    // prognoza musi się policzyć od nowa.
    _changes = widget.history.changes.listen((_) => _load());
    _load();
  }

  @override
  void dispose() {
    unawaited(_changes.cancel());
    super.dispose();
  }

  void _load() {
    widget.history.loadAll().then((workouts) {
      if (mounted) setState(() => _history = TrainingHistory(workouts));
    }, onError: (Object _) {});
  }

  /// Czy ćwiczenie z testu jest jeszcze w planie; mogło zniknąć po zmianach
  /// w kreatorze.
  bool _isInPlan(TestedExercise tested) =>
      widget.plan.strengthExerciseNamed(tested.name) != null;

  Map<String, TestPrediction> _predictions(AppSettings settings) =>
      switch (_history) {
        final history? => TestReadiness.predict(
          widget.test,
          widget.plan,
          history,
          settings.experimentalModel,
        ),
        null => const {},
      };

  void _start(Map<String, TestPrediction> predictions) {
    final route = SessionScreen.test(
      widget.test,
      widget.plan,
      widget.history,
      predictions: predictions,
      bodyWeightKg: _history?.latestBodyWeightKg,
    );
    if (route != null) Navigator.of(context).push(route);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final settings =
        SettingsScope.maybeOf(context)?.current ?? const AppSettings();
    final now = clock.now();
    final test = widget.test;
    final days = test.daysUntil(now);
    final phase = test.phaseAt(now);
    final predictions = _predictions(settings);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: colors.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Row(
                spacing: 8,
                children: [
                  Icon(Icons.flag_outlined, color: colors.primary),
                  Expanded(
                    child: Text(
                      tr(
                        'Test ${formatShortDate(test.date)} · ${formatDaysLeft(days)}',
                        'Test ${formatShortDate(test.date)} · '
                            '${formatDaysLeft(days)}',
                      ),
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
              Text(_phaseText(test, phase), style: muted),
              for (final tested in test.exercises)
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${tested.name} · ${tested.label}: ',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      TextSpan(
                        text: _isInPlan(tested)
                            ? _predictionText(predictions[tested.name])
                            : tr('nie ma go w planie', 'not in the plan'),
                      ),
                    ],
                  ),
                  style: theme.textTheme.bodyMedium,
                ),
              if (!test.exercises.any(_isInPlan))
                Text(
                  tr(
                    'Żadnego ćwiczenia z tego testu nie ma już w planie. '
                        'Popraw datę testu w edycji planu.',
                    'None of the exercises from this test are in the plan any '
                        'more. Change the test in the plan editor.',
                  ),
                  style: muted?.copyWith(color: colors.error),
                )
              else if (days <= TestDay.finalDays)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: FilledButton.icon(
                    onPressed: () => _start(predictions),
                    icon: const Icon(Icons.flag_rounded),
                    label: Text(tr('Rozpocznij test', 'Start test')),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _predictionText(TestPrediction? prediction) {
    if (prediction == null) {
      return _history == null
          ? '…'
          : tr(
              'za mało treningów na prognozę',
              'not enough workouts for a forecast',
            );
    }
    return [prediction.valueText, ?prediction.direction?.label].join(', ');
  }

  static String _phaseText(TestDay test, TaperPhase? phase) {
    if (test.taper == TaperMode.own) {
      return phase == TaperPhase.testDay
          ? tr(
              'Dziś test. Taper według planu trenera.',
              'Test today. Taper as set in the coach’s plan.',
            )
          : tr(
              'Taper według planu trenera; aplikacja nie zmienia treningów.',
              'Taper as set in the coach’s plan; the app does not change '
                  'the workouts.',
            );
    }
    return switch (phase) {
      null => tr(
        'Taper ${test.taper.label} od ${formatShortDate(test.taperStart!)}: '
            'mniej serii, te same powtórzenia i RIR, bez izolacji.',
        '${test.taper.label} taper from '
            '${formatShortDate(test.taperStart!)}: fewer sets, same '
            'reps and RIR, no isolation.',
      ),
      TaperPhase.taper => tr(
        'Trwa taper: mniej serii, te same powtórzenia i RIR, bez izolacji.',
        'Taper in progress: fewer sets, same reps and RIR, no '
            'isolation.',
      ),
      TaperPhase.finalDays => tr(
        'Ostatnie dni przed testem: najlepiej odpocznij. Trening zaczęty '
            'teraz będzie bardzo lekki.',
        'Last days before the test: rest if you can. A workout '
            'started now will be very light.',
      ),
      TaperPhase.testDay => tr(
        'Dziś test. Powodzenia!',
        'Test today. Good luck!',
      ),
    };
  }
}
