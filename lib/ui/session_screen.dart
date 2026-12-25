import 'dart:async';
import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../data/history_repository.dart';
import '../domain/app_settings.dart';
import '../domain/workout_origin.dart';
import '../domain/completed_workout.dart';
import '../domain/endurance_progress.dart';
import '../domain/errors.dart';
import '../domain/formatting.dart';
import '../domain/exercise.dart';
import '../domain/language.dart';
import '../domain/strength_test.dart';
import '../domain/test_prediction.dart';
import '../domain/todays_workout.dart';
import '../domain/workout_variant.dart';
import '../domain/progress.dart';
import '../domain/progression.dart';
import '../domain/set_correction.dart';
import '../domain/set_result.dart';
import '../domain/strength_model.dart';
import '../domain/workout.dart';
import '../domain/training_plan.dart';
import '../domain/workout_session.dart';
import 'countdown_controller.dart';
import 'screen_awake.dart';
import 'settings_controller.dart';
import 'summary_screen.dart';
import 'theme.dart';
import 'widgets/body_weight_sheet.dart';
import 'widgets/circle_button.dart';
import 'widgets/endurance_page.dart';
import 'widgets/exercise_notes_sheet.dart';
import 'widgets/exercise_page.dart';
import 'widgets/leave_workout_sheet.dart';
import 'widgets/rest_bar.dart';
import 'widgets/rest_view.dart';

/// Przebieg treningu: ćwiczenia przesuwane w bok, od rozgrzewki do końca.
class SessionScreen extends StatefulWidget {
  const SessionScreen({
    super.key,
    required this.session,
    required this.history,
    this.initialStep = 0,
    this.isSaved = false,
  });

  final WorkoutSession session;
  final HistoryRepository history;

  /// Ćwiczenie widoczne na początku, np. to, na którym przerwano trening.
  final int initialStep;

  /// Czy ten trening jest już zapisany na wypadek zamknięcia aplikacji.
  final bool isSaved;

  /// Otwiera trening [workout] z planu [plan], w odmianie na dziś; z [replace]
  /// zamiast bieżącego ekranu.
  ///
  /// Najpierw czyta historię, bo po dłuższej przerwie trening ma mniej serii.
  /// Drugie dotknięcie w tym czasie nic nie robi, żeby nie otworzyć dwóch
  /// treningów.
  static Future<void> start(
    BuildContext context,
    TrainingPlan plan,
    Workout workout,
    HistoryRepository history, {
    bool replace = false,
  }) async {
    if (_isStarting) return;
    _isStarting = true;
    final navigator = Navigator.of(context);
    final settings = SettingsScope.read(context) ?? const AppSettings();
    TrainingHistory? past;
    try {
      past = TrainingHistory(await history.loadAll().timeout(_patience));
    } on Exception {
      // Bez historii nie ma przerwy ani podpowiedzi, a trening i tak działa.
    } finally {
      _isStarting = false;
    }
    if (!context.mounted) return;
    final route = _route(plan, workout, history, settings, past);
    replace
        ? unawaited(navigator.pushReplacement(route))
        : unawaited(navigator.push(route));
  }

  static bool _isStarting = false;

  /// Najdłuższe czekanie na historię: trening ma ruszyć także wtedy, gdy baza
  /// przeglądarki nie odpowiada.
  static const _patience = Duration(seconds: 2);

  /// Wchodzi z dołu i nie zamyka się przesunięciem od krawędzi, bo ten gest
  /// zmienia w treningu ćwiczenie.
  ///
  /// Trening powstaje tu, a nie w budowaniu strony, bo strona buduje się na
  /// nowo np. po zmianie motywu i nie może wtedy zacząć treningu od zera.
  /// Z tego samego powodu fazę taperu liczy się teraz, a nie przy budowaniu
  /// listy treningów, która mogła powstać wczoraj.
  static Route<void> _route(
    TrainingPlan plan,
    Workout workout,
    HistoryRepository history,
    AppSettings settings,
    TrainingHistory? past,
  ) {
    final now = clock.now();
    final today = TodaysWorkout.of(
      plan,
      workout,
      now: now,
      settings: settings,
      comeback: past?.comebackAt(now),
    );
    final session = WorkoutSession(
      workout: today.workout,
      startedAt: now,
      assistantEnabled: plan.assistantEnabled,
      origin: plan.originOf(workout.name, now: now),
      variant: today.variant,
    );
    return MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => SessionScreen(session: session, history: history),
    );
  }

  /// Dzień testu [test] z planu [plan]: podejścia z podpowiedzią ciężaru
  /// z prognozy [predictions] albo seria do upadku. `null`, gdy w planie nie
  /// ma żadnego ćwiczenia z testu.
  static Route<void>? test(
    TestDay test,
    TrainingPlan plan,
    HistoryRepository history, {
    Map<String, TestPrediction> predictions = const {},
    double? bodyWeightKg,
  }) {
    final workout = TestWorkout.build(test, plan, predictions: predictions);
    if (workout == null) return null;
    final targets = <int, double>{};
    final firstWeights = <int, double>{};
    for (final (index, step) in workout.steps.indexed) {
      final exercise = step.exercise;
      if (!step.recordsResults || exercise is! StrengthExercise) continue;
      final tested = test.exerciseNamed(exercise.name);
      if (tested == null) continue;
      // Prognozy są pod nazwą z testu, która może mieć inną wielkość liter.
      final prediction = predictions[tested.name];
      final body = exercise.usesBodyweight ? bodyWeightKg ?? 0 : 0.0;
      if (prediction == null) {
        // Bez historii znany jest tylko ciężar AMRAP podany w kilogramach.
        if (tested.load?.kilograms case final load?) firstWeights[index] = load;
      } else if (tested.hasAttempts) {
        final total = prediction.value + body;
        targets[index] = total;
        firstWeights[index] =
            Attempts.planned(0, total, stepKg: exercise.weightStepKg) - body;
      } else if (prediction.loadKg case final load?) {
        firstWeights[index] = load;
      }
    }
    final now = clock.now();
    final session = WorkoutSession(
      workout: workout,
      startedAt: now,
      origin: plan.originOf(WorkoutOrigin.testName, now: now),
      assistantEnabled: plan.assistantEnabled,
      variant: WorkoutVariant.test,
      attemptTargets: targets,
    );
    for (final MapEntry(key: index, value: kilograms) in firstWeights.entries) {
      try {
        // Z masą ciała zero to podejście bez obciążenia.
        session.setTargetWeight(index, math.max(0, kilograms));
      } on AppException {
        // Bez ciężaru docelowego test działa, tylko bez wyliczonej
        // rozgrzewki.
      }
    }
    return MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => SessionScreen(session: session, history: history),
    );
  }

  /// Powrót do treningu przerwanego zamknięciem aplikacji.
  static Route<void> resume(SavedSession saved, HistoryRepository history) =>
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => SessionScreen(
          session: saved.session,
          history: history,
          initialStep: saved.stepIndex,
          isSaved: true,
        ),
      );

  @override
  State<SessionScreen> createState() => _SessionScreenState();
}

/// Trwająca lub właśnie zakończona przerwa.
///
/// Należy do ekranu, a nie do strony ćwiczenia, więc odlicza się dalej po
/// przejściu do innego ćwiczenia.
class _Rest {
  _Rest({
    required Duration duration,
    required this.title,
    required this.nextStep,
    this.isBetweenSides = false,
    this.savedSet,
  }) : controller = CountdownController(duration)..start();

  final CountdownController controller;
  final String title;

  /// Krok, do którego prowadzi koniec przerwy.
  final int nextStep;
  final bool isBetweenSides;
  final String? savedSet;
}

class _SessionScreenState extends State<SessionScreen> {
  late final _pages = PageController(initialPage: widget.initialStep);
  late int _current = widget.initialStep;
  bool _hasWarnedAboutSaving = false;
  late bool _isSaved = widget.isSaved;
  bool _keepsScreenOn = false;
  AppSettings _settings = const AppSettings();

  _Rest? _rest;

  /// Czy przerwa zajmuje cały ekran, czy tylko pasek na dole.
  bool _isRestExpanded = false;

  /// Wyniki kolejnych ćwiczeń z wcześniejszych treningów. Pusta lista,
  /// dopóki historia się nie wczyta albo gdy nie da się jej odczytać.
  List<PreviousPerformance?> _previous = const [];

  /// Krzywa powtórzeń kolejnych ćwiczeń z historii, do korekty w trakcie
  /// treningu; `null`, gdy ćwiczenia nie było w historii.
  List<StrengthState?> _curves = const [];

  /// Krzywa z modelu eksperymentalnego do podejść w teście.
  List<StrengthState?> _testCurves = const [];

  /// Ostatnie wyniki protokołów wytrzymałościowych, według numeru kroku.
  Map<int, EnduranceEntry> _previousEndurance = const {};

  WorkoutSession get _session => widget.session;
  List<WorkoutStep> get _steps => _session.workout.steps;

  @override
  void initState() {
    super.initState();
    unawaited(_loadPrevious());
  }

  /// Bez historii trening działa jak dawniej, więc błąd odczytu nie
  /// przerywa treningu.
  Future<void> _loadPrevious() async {
    List<CompletedWorkout> workouts;
    try {
      workouts = await widget.history.loadAll();
    } on Exception {
      workouts = const [];
    }
    if (!mounted) return;
    final past = TrainingHistory(workouts);
    final previous = [
      for (final step in _steps)
        step.recordsResults ? _previousFor(past, step.exercise) : null,
    ];
    for (final (index, step) in _steps.indexed) {
      _suggestTargetWeight(index, step, previous[index]);
      if (previous[index]?.advice?.relief case final relief?
          when !_session.isFinished) {
        _session.setRelief(index, relief);
      }
    }
    final model = _settings.oneRepMaxModel;
    final curves = [
      for (final step in _steps)
        switch (past.exerciseNamed(step.exercise.name)) {
          final summary? when step.recordsResults => model.stateAt(
            StrengthSample.fromSummary(summary),
            _session.startedAt,
          ),
          _ => null,
        },
    ];
    final experimental = _settings.experimentalModel;
    final testCurves = _session.variant != WorkoutVariant.test
        ? const <StrengthState?>[]
        : [
            for (final step in _steps)
              switch (past.exerciseNamed(step.exercise.name)) {
                final summary? when step.recordsResults => experimental.stateAt(
                  StrengthSample.fromSummary(summary),
                  _session.startedAt,
                ),
                _ => null,
              },
          ];
    final endurance = EnduranceHistory(workouts);
    setState(() {
      _previous = previous;
      _curves = curves;
      _testCurves = testCurves;
      _previousEndurance = {
        for (final (index, step) in _steps.indexed)
          if (step.exercise case final EnduranceExercise exercise)
            index: ?endurance.previousFor(exercise),
      };
    });
    if (_session.workout.usesBodyweight && _session.bodyWeightKg == null) {
      await _askBodyWeight(past.latestBodyWeightKg, isStarting: true);
    }
  }

  /// Poprzedni wynik z podpowiedzią asystenta, z prostym skokiem, gdy
  /// asystent jest wyłączony w ustawieniach, albo bez żadnej zmiany, gdy
  /// wyłączył go plan.
  PreviousPerformance? _previousFor(TrainingHistory past, Exercise exercise) {
    final variant = _session.variant;
    if (variant == WorkoutVariant.test) {
      return past.previousFor(exercise, isTest: true)?.withAdvice(null);
    }
    final previous = past.previousFor(exercise);
    final settings = _settings;
    if (!_session.assistantEnabled || !settings.suggestsWeights) {
      // Taper nie zależy od asystenta: ciężar zostaje jak ostatnio, choć
      // serii jest mniej niż w poprzednim zapisie.
      if (variant != null && variant.isReduced && previous != null) {
        return previous.withAdvice(_sameWeight(variant, exercise, previous));
      }
      return _session.assistantEnabled ? previous : previous?.withAdvice(null);
    }
    return ProgressionAdvisor(settings.oneRepMaxModel).previousFor(
      past,
      exercise,
      today: _session.startedAt,
      variant: _session.variant,
    );
  }

  /// Ciężar jak ostatnio w taperze bez asystenta; `null`, gdy ostatnio był
  /// bez ciężaru.
  static WeightAdvice? _sameWeight(
    WorkoutVariant variant,
    Exercise exercise,
    PreviousPerformance previous,
  ) {
    final weights = previous.log.results.map((result) => result.weightKg);
    final heaviest = weights.nonNulls.fold<double?>(
      null,
      (heaviest, kg) => heaviest == null || kg > heaviest ? kg : heaviest,
    );
    if (heaviest == null) return null;
    return WeightAdvice.reduced(
      variant,
      heaviest,
      reps: null,
      reserve: exercise.reserveForSet(0),
      isBodyweightOnly: exercise.usesBodyweight && heaviest <= 0,
    );
  }

  /// Czy po serii pokazywać propozycję na następną: w teście zawsze (to
  /// podpowiedź kolejnego podejścia), a poza nim, gdy plan i ustawienia
  /// pozwalają asystentowi.
  bool get _correctsSets =>
      _session.variant == WorkoutVariant.test ||
      (_session.assistantEnabled && _settings.correctsSets);

  /// Korekta następnej serii ćwiczenia z kroku [index], a w teście
  /// następne podejście.
  CorrectionFor? _correctionFor(int index) {
    final exercise = _steps[index].exercise;
    if (exercise is! StrengthExercise || !exercise.tracksWeight) return null;
    if (_session.variant == WorkoutVariant.test) {
      final target = _session.attemptTargets[index];
      if (target == null) return null;
      final corrector = AttemptCorrector(
        targetKg: target,
        curve:
            _testCurves.elementAtOrNull(index) ??
            StrengthState(
              oneRepMaxKg: target,
              k: ExperimentalModel.startK,
              reserveCorrection: _settings.reserveCorrection,
            ),
        bodyWeightKg: _session.bodyWeightKg,
      );
      return (today, nextSetIndex) =>
          corrector.after(exercise, today, nextSetIndex);
    }
    final corrector = SetCorrector(onlyDown: _session.reliefFor(index) != null);
    return (today, nextSetIndex) => corrector.after(
      exercise: exercise,
      today: today,
      nextSetIndex: nextSetIndex,
      curve: _curves.elementAtOrNull(index),
      bodyWeightKg: _session.bodyWeightKg,
    );
  }

  /// Masa ciała na początek treningu albo jej poprawka. Bez żadnej znanej
  /// masy trening nie rusza: „Wróć” zamyka go.
  Future<void> _askBodyWeight(double? known, {required bool isStarting}) async {
    final kilograms = await showBodyWeightSheet(
      context,
      action: isStarting
          ? tr('Zacznij trening', 'Start workout')
          : tr('Zapisz', 'Save'),
      initial: known,
      isRequired: isStarting && known == null,
    );
    if (!mounted) return;
    final chosen = kilograms ?? known;
    if (chosen == null) {
      Navigator.of(context).pop();
      return;
    }
    _session.setBodyWeight(chosen);
    _changed();
  }

  /// Rozgrzewka i serie w drodze do top setu liczą się od dzisiejszego
  /// ciężaru roboczego, więc ciężar docelowy dostaje podpowiedź najcięższej
  /// serii. Użytkownik może go zmienić albo usunąć.
  void _suggestTargetWeight(
    int index,
    WorkoutStep step,
    PreviousPerformance? previous,
  ) {
    if (!step.exercise.usesTargetWeight ||
        _session.isFinished ||
        _session.targetWeightFor(index) != null ||
        _session.resultsFor(index).isNotEmpty) {
      return;
    }
    final weight = previous?.suggestedWeight(
      step.exercise.setsBeforeTop,
      side: step.exercise.startSide,
    );
    if (weight == null) return;
    try {
      _session.setTargetWeight(index, weight);
    } on AppException {
      // Np. ciężar mniejszy niż sama sztanga: rozgrzewka czeka na użytkownika.
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Bez ustawień, np. w teście samego ekranu, obowiązują wartości domyślne.
    _settings = SettingsScope.maybeOf(context)?.current ?? const AppSettings();
    final keep = _settings.keepScreenOn;
    if (keep != _keepsScreenOn) {
      _keepsScreenOn = keep;
      unawaited(keepScreenOn(keep));
    }
  }

  @override
  void dispose() {
    if (_keepsScreenOn) unawaited(keepScreenOn(false));
    _rest?.controller.dispose();
    _pages.dispose();
    super.dispose();
  }

  /// Zapisuje postęp po każdej zmianie, żeby trening przetrwał zamknięcie
  /// aplikacji. Trening bez żadnej serii i protokołu nie ma czego chronić,
  /// więc usuwa tylko swój wcześniejszy zapis, a cudzego nie rusza.
  void _persist() {
    if (_session.isFinished) return;
    final hasProgress = _session.hasProgress;
    if (!hasProgress && !_isSaved) return;
    _isSaved = hasProgress;
    final history = widget.history;
    final saving = hasProgress
        ? history.saveUnfinished((
            session: _session,
            stepIndex: _current,
            savedAt: clock.now(),
          ))
        : history.discardUnfinished();
    saving.then<void>(
      (_) {},
      onError: (Object error) {
        // Jeden komunikat wystarczy, nawet jeśli każdy kolejny zapis zawiedzie.
        if (!mounted || _hasWarnedAboutSaving) return;
        _hasWarnedAboutSaving = true;
        final reason = error is AppException ? ' ${error.message}' : '';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr(
                'Postęp treningu nie zapisuje się na wypadek zamknięcia '
                    'aplikacji.$reason',
                'Workout progress is not being saved in case the app '
                    'closes.$reason',
              ),
            ),
          ),
        );
      },
    );
  }

  void _changed() {
    setState(() {});
    _persist();
  }

  void _goTo(int index) => _pages.animateToPage(
    index,
    duration: const Duration(milliseconds: 300),
    curve: Curves.easeOutCubic,
  );

  void _startRest(_Rest rest) {
    FocusScope.of(context).unfocus();
    _rest?.controller.dispose();
    setState(() {
      _rest = rest;
      _isRestExpanded = true;
    });
  }

  void _stopRest() {
    _rest?.controller.dispose();
    setState(() {
      _rest = null;
      _isRestExpanded = false;
    });
  }

  /// Zwija przerwę i pokazuje krok, który będzie po niej.
  void _peekNext(_Rest rest) {
    setState(() => _isRestExpanded = false);
    _pages.jumpToPage(rest.nextStep);
  }

  void _finishRest(_Rest rest) {
    _pages.jumpToPage(rest.nextStep);
    _stopRest();
  }

  void _setSaved(SetResult result) {
    _persist();
    final exercise = _steps[_current].exercise;
    // Po pierwszej stronie od razu odlicza się czas do drugiej.
    if (_session.pendingSide(_current) != null) {
      if (!exercise.hasSideRest) return setState(() {});
      return _startRest(
        _Rest(
          duration: exercise.sideRest,
          title: tr('Zmiana strony', 'Switch sides'),
          nextStep: _current,
          isBetweenSides: true,
          savedSet: _describeResult(result),
        ),
      );
    }
    final next = _session.stepAfterSet(_current);
    if (next == null || !exercise.hasRest) {
      setState(() {});
      return;
    }
    _startRest(
      _Rest(
        duration: exercise.rest,
        title: tr('Przerwa po serii', 'Rest after the set'),
        nextStep: next,
        savedSet: _describeResult(result),
      ),
    );
  }

  static String _describeResult(SetResult result) => switch (result.side) {
    final side? => tr(
      '${side.label} strona, ${result.summary}',
      '${side.label} side, ${result.summary}',
    ),
    null => result.summary,
  };

  /// Przerwa włączona ręcznie, np. między seriami rozgrzewkowymi.
  void _restNow() => _startRest(
    _Rest(
      duration: _steps[_current].exercise.rest,
      title: tr('Przerwa', 'Rest'),
      nextStep: _current,
    ),
  );

  Future<void> _finish() async {
    final CompletedWorkout completed;
    try {
      completed = _session.finish(clock.now());
    } on AppException catch (error) {
      // Np. protokół przerwany w pierwszej sekundzie: nie ma czego zapisać.
      setState(() {});
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
      return;
    }
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => SummaryScreen(
          workout: completed,
          history: widget.history,
          assistantEnabled: _session.assistantEnabled,
        ),
      ),
    );
  }

  /// Wyjście z treningu. Pyta tylko wtedy, gdy jest co stracić.
  Future<void> _leave() async {
    if (!_session.hasProgress) return Navigator.of(context).pop();
    if (_session.isComplete) return _finish();
    final choice = await showWorkoutChoiceSheet(
      context,
      title: tr('Zakończyć trening?', 'Finish the workout?'),
      details: describeProgress(_session),
      choices: const [
        WorkoutChoice.save,
        WorkoutChoice.discard,
        WorkoutChoice.resume,
      ],
    );
    if (!mounted) return;
    switch (choice) {
      case WorkoutChoice.save:
        await _finish();
      case WorkoutChoice.discard:
        unawaited(widget.history.discardUnfinished().catchError((_) {}));
        Navigator.of(context).pop();
      case WorkoutChoice.resume || null:
    }
  }

  @override
  Widget build(BuildContext context) {
    final rest = _rest;
    final showsRest = rest != null && _isRestExpanded;
    return PopScope(
      canPop: !_session.hasProgress && !showsRest,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        showsRest ? setState(() => _isRestExpanded = false) : _leave();
      },
      child: Stack(
        children: [
          // Trening pod spodem zostaje, tylko go nie widać.
          Offstage(offstage: showsRest, child: _workout(context)),
          if (showsRest)
            TweenAnimationBuilder(
              tween: Tween<double>(begin: 0, end: 1),
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
              builder: (_, value, child) => Opacity(
                opacity: value,
                child: Transform.scale(
                  scale: 0.96 + 0.04 * value,
                  child: child,
                ),
              ),
              child: RestView(
                controller: rest.controller,
                title: rest.title,
                savedSet: rest.savedSet,
                target: _describeTarget(rest),
                onMinimize: () => setState(() => _isRestExpanded = false),
                onPeek: () => _peekNext(rest),
                onDone: () => _finishRest(rest),
              ),
            ),
        ],
      ),
    );
  }

  RestTarget _describeTarget(_Rest rest) {
    final index = rest.nextStep;
    final exercise = _steps[index].exercise;
    final set = _session.setsDoneIn(index);
    final reserve = exercise.reserveForSet(set);
    final side = _session.pendingSide(index) ?? _session.startSideFor(index);
    final block = _session.workout.blockAt(index);
    return (
      label: switch (index) {
        _ when rest.isBetweenSides => tr('Druga strona', 'Other side'),
        _ when index == _current => tr('Następna seria', 'Next set'),
        _ when _current >= block.start && _current < block.end => tr(
          'Następne w superserii',
          'Next in the superset',
        ),
        _ => tr('Następne ćwiczenie', 'Next exercise'),
      },
      title: exercise.name,
      subtitle: [
        exercise.describeNextSet(_session.resultsFor(index), side: side),
        if (side != null) tr('${side.label} strona', '${side.label} side'),
        ?exercise.targetFor(set),
        if (reserve != null) '${exercise.measure.reserveLabel} $reserve',
        // Ciężar warto znać już w przerwie, żeby go zmienić.
        if (exercise.loadAfter(
              _session.resultsFor(index),
              set,
              targetKg: _session.targetWeightFor(index),
              side: side,
              bodyWeightKg: _session.bodyWeightKg ?? 0,
            )
            case final kg?)
          '${formatWeight(kg)} kg',
      ].join(' · '),
    );
  }

  Widget _workout(BuildContext context) {
    final exercise = _steps[_current].exercise;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        toolbarHeight: 64,
        titleSpacing: screenPadding,
        title: Row(
          spacing: 16,
          children: [
            CircleButton(
              icon: Icons.close_rounded,
              tooltip: tr('Zakończ trening', 'Finish workout'),
              onPressed: _leave,
            ),
            Expanded(child: _Progress(_session.workout, _current)),
            if (hasExerciseNotes(exercise))
              CircleButton(
                icon: Icons.info_outline_rounded,
                tooltip: tr('Opis ćwiczenia', 'Exercise description'),
                onPressed: () => showExerciseNotes(context, exercise),
              )
            else
              const SizedBox(width: 44),
          ],
        ),
      ),
      body: PageView.builder(
        controller: _pages,
        onPageChanged: (index) {
          // Ćwiczenie zostaje w pamięci razem z klawiaturą, jeśli była otwarta.
          FocusManager.instance.primaryFocus?.unfocus();
          setState(() => _current = index);
          _persist();
        },
        itemCount: _steps.length,
        itemBuilder: (_, index) =>
            _steps[index].exercise is EnduranceExercise &&
                _steps[index].recordsResults
            ? EndurancePage(
                session: _session,
                stepIndex: index,
                previous: _previousEndurance[index],
                onChanged: _changed,
              )
            : ExercisePage(
                session: _session,
                stepIndex: index,
                previous: _previous.elementAtOrNull(index),
                onChangeBodyWeight: () =>
                    _askBodyWeight(_session.bodyWeightKg, isStarting: false),
                onChanged: _changed,
                onSetSaved: _setSaved,
                correctionFor: _correctsSets ? _correctionFor(index) : null,
              ),
      ),
      bottomNavigationBar: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_rest case final rest?)
              RestBar(
                controller: rest.controller,
                onExpand: () => setState(() => _isRestExpanded = true),
                onClose: _stopRest,
              ),
            _navigation(context),
          ],
        ),
      ),
    );
  }

  Widget _navigation(BuildContext context) {
    final step = _steps[_current];
    final next = _session.nextStepAfter(_current);
    // Główną akcją jest zapis serii, a dopiero potem przejście dalej.
    final isMainAction =
        !step.recordsResults || _session.isStepComplete(_current);
    final style = FilledButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 14),
    );
    final label = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        next == null
            ? tr('Zakończ trening', 'Finish workout')
            : tr('Następne', 'Next'),
      ),
    );
    final onPressed = next == null ? _leave : () => _goTo(next);
    return Padding(
      padding: const EdgeInsets.fromLTRB(screenPadding, 10, screenPadding, 12),
      child: Row(
        spacing: 10,
        children: [
          CircleButton(
            icon: Icons.chevron_left_rounded,
            tooltip: tr('Poprzednie', 'Previous'),
            size: 52,
            onPressed: _current == 0 ? null : () => _goTo(_current - 1),
          ),
          if (step.exercise.hasRest && _rest == null)
            Tooltip(
              message: tr('Zacznij przerwę', 'Start rest'),
              child: FilledButton.tonalIcon(
                onPressed: _restNow,
                style: style,
                icon: const Icon(Icons.timer_outlined),
                label: Text(formatDuration(step.exercise.rest)),
              ),
            ),
          Expanded(
            child: isMainAction
                ? FilledButton(onPressed: onPressed, style: style, child: label)
                : FilledButton.tonal(
                    onPressed: onPressed,
                    style: style,
                    child: label,
                  ),
          ),
        ],
      ),
    );
  }
}

/// Postęp w bieżącej części treningu: jeden odcinek na ćwiczenie.
class _Progress extends StatelessWidget {
  const _Progress(this.workout, this.current);

  final Workout workout;
  final int current;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final phase = workout.steps[current].phase;
    final total = workout.exercisesIn(phase).length;
    final position =
        current - workout.steps.indexWhere((step) => step.phase == phase);
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 7,
      children: [
        Row(
          spacing: total > 12 ? 2 : 4,
          children: [
            for (var index = 0; index < total; index++)
              Expanded(
                child: Container(
                  height: 6,
                  // Bieżące ćwiczenie ma kolor odliczania, żeby od razu było
                  // widać, gdzie się jest; zrobione mają kolor części.
                  decoration: BoxDecoration(
                    color: index == position
                        ? colors.secondary
                        : index < position
                        ? phase == WorkoutPhase.main
                              ? colors.primary
                              : colors.onSurfaceVariant
                        : colors.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
          ],
        ),
        Text(
          tr(
            '${phase.label} · ${position + 1} z $total',
            '${phase.label} · ${position + 1} of $total',
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelMedium?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
