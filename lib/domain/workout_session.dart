import 'workout_origin.dart';
import 'comeback.dart';
import 'completed_workout.dart';
import 'endurance_result.dart';
import 'errors.dart';
import 'exercise.dart';
import 'formatting.dart';
import 'language.dart';
import 'protocol_run.dart';
import 'ramp_up.dart';
import 'set_result.dart';
import 'workout.dart';
import 'training_plan.dart';
import 'workout_variant.dart';

/// Trening w trakcie wykonywania.
///
/// Wyniki są prywatne i zmieniają się tylko przez [logSet] i [undoLastSet],
/// które pilnują reguł: nie ma wyników w rozgrzewce, serii ponad plan ani
/// zmian po zakończeniu.
class WorkoutSession {
  WorkoutSession({
    required this.workout,
    required this.startedAt,
    this.assistantEnabled = true,
    this.origin,
    this.variant,
    Map<int, double> attemptTargets = const {},
  }) : attemptTargets = Map.unmodifiable(attemptTargets),
       _results = [for (final _ in workout.steps) <SetResult>[]] {
    if (!workout.canStart) {
      throw SessionStateException(
        tr(
          '${workout.name}: dodaj co najmniej 1 ćwiczenie główne.',
          '${workout.name}: add at least 1 main exercise.',
        ),
      );
    }
  }

  final Workout workout;
  final DateTime startedAt;

  /// Czy plan, z którego pochodzi trening, pozwala asystentowi podpowiadać
  /// zmiany ([TrainingPlan.assistantEnabled]).
  final bool assistantEnabled;

  /// Z którego planu i treningu to jest. Przechodzi do historii.
  final WorkoutOrigin? origin;

  /// Odmiana treningu, np. lżejszy tydzień, taper albo test; [workout] jest
  /// już zmieniony. `null` dla zwykłego treningu.
  final WorkoutVariant? variant;

  /// W teście: prognoza wyniku (całkowity ciężar) dla kroków z podejściami,
  /// od której liczy się kolejne podejścia. Kluczem jest numer kroku.
  final Map<int, double> attemptTargets;

  /// Wyniki kolejnych kroków, w kolejności [Workout.steps].
  final List<List<SetResult>> _results;

  /// Ciężary docelowe, od których liczy się serie rozgrzewkowe, i numery
  /// odhaczonych serii rozgrzewkowych. Kluczem jest numer kroku.
  final Map<int, double> _targetWeights = {};
  final Map<int, Set<int>> _doneRampSets = {};
  final Map<int, Relief> _reliefs = {};

  /// Protokoły wytrzymałościowe rozpoczęte w kolejnych krokach.
  final Map<int, ProtocolRun> _runs = {};
  bool _isFinished = false;
  double? _bodyWeightKg;

  bool get isFinished => _isFinished;

  /// Masa ciała z dnia treningu; `null`, dopóki jej nie podano.
  double? get bodyWeightKg => _bodyWeightKg;

  void setBodyWeight(double kilograms) {
    _requireActive();
    _bodyWeightKg = checkBodyWeight(kilograms);
  }

  /// Ulga po przerwie w kroku [stepIndex]; `null`, gdy jej nie ma.
  Relief? reliefFor(int stepIndex) => _reliefs[_checkedIndex(stepIndex)];

  void setRelief(int stepIndex, Relief relief) {
    _requireActive();
    _reliefs[_checkedIndex(stepIndex)] = relief;
  }

  /// Liczba pełnych serii. W ćwiczeniu jednostronnym seria to obie strony.
  int get completedSets {
    var sets = 0;
    for (var index = 0; index < _results.length; index++) {
      sets += setsDoneIn(index);
    }
    return sets;
  }

  /// Zapisane i zaplanowane serie bez protokołów wytrzymałościowych, które
  /// nie są seriami.
  ({int done, int planned}) get setProgress {
    var done = 0, planned = 0;
    for (final (index, step) in workout.steps.indexed) {
      if (!step.recordsResults || step.exercise is EnduranceExercise) continue;
      done += setsDoneIn(index);
      planned += step.exercise.expectedSets(_results[index]);
    }
    return (done: done, planned: planned);
  }

  /// Czy wszystko, co jest w planie treningu, jest już zapisane.
  bool get isComplete => workout.steps.indexed.every(
    (entry) => !entry.$2.recordsResults || isStepComplete(entry.$1),
  );

  /// Czy jest choć jeden wynik, także samej pierwszej strony.
  bool get hasResults => _results.any((results) => results.isNotEmpty);

  /// Czy jest co stracić: wynik albo trwający protokół.
  bool get hasProgress => hasResults || _runs.isNotEmpty;

  /// Czy jest protokół, którego wyniku jeszcze nie zapisano.
  bool get hasUnsavedRun =>
      _runs.keys.any((stepIndex) => _results[stepIndex].isEmpty);

  /// Przebieg protokołu w kroku [stepIndex]; `null`, dopóki się nie zacznie.
  ProtocolRun? runFor(int stepIndex) => _runs[_checkedIndex(stepIndex)];

  /// Zaczyna protokół wytrzymałościowy w kroku [stepIndex].
  ProtocolRun startRun(int stepIndex, DateTime now) {
    _requireActive();
    final exercise = _enduranceAt(stepIndex);
    return _runs[stepIndex] ??= ProtocolRun(
      exercise.protocol.steps,
      startedAt: now,
    );
  }

  /// Wstawia przebieg odtworzony z zapisu.
  void restoreRun(int stepIndex, ProtocolRun run) {
    _requireActive();
    _enduranceAt(stepIndex);
    _runs[stepIndex] = run;
  }

  /// Usuwa przebieg, np. żeby zacząć protokół od nowa.
  void discardRun(int stepIndex) {
    _requireActive();
    _runs.remove(_checkedIndex(stepIndex));
  }

  EnduranceExercise _enduranceAt(int stepIndex) {
    final step = workout.steps[_checkedIndex(stepIndex)];
    final exercise = step.exercise;
    return exercise is EnduranceExercise && step.recordsResults
        ? exercise
        : throw SessionStateException(
            tr(
              '${exercise.name}: to nie jest trening wytrzymałościowy.',
              '${exercise.name}: this is not an endurance workout.',
            ),
          );
  }

  /// Pełne serie w kroku [stepIndex].
  int setsDoneIn(int stepIndex) => workout
      .steps[_checkedIndex(stepIndex)]
      .exercise
      .setsIn(_results[stepIndex]);

  /// Strona, której brakuje w bieżącej serii; `null`, gdy seria jest pełna
  /// albo ćwiczenie nie ma stron.
  Side? pendingSide(int stepIndex) => workout
      .steps[_checkedIndex(stepIndex)]
      .exercise
      .pendingSide(_results[stepIndex]);

  /// Strona, która jako jedyna ma jeszcze serie; `null`, gdy mają je obie.
  Side? soloSide(int stepIndex) => workout
      .steps[_checkedIndex(stepIndex)]
      .exercise
      .soloSide(_results[stepIndex]);

  /// Strona, od której zaczyna się następna seria: jedyna, która ma jeszcze
  /// serie, z planu, a bez niego ta sama co w poprzedniej serii; `null`, gdy
  /// wybór należy do użytkownika.
  Side? startSideFor(int stepIndex) {
    final exercise = workout.steps[_checkedIndex(stepIndex)].exercise;
    if (!exercise.perSide) return null;
    final results = _results[stepIndex];
    if (soloSide(stepIndex) case final side?) return side;
    if (exercise.startSide case final side?) return side;
    if (results.isEmpty) return null;
    return results[(results.length - 1) ~/ 2 * 2].side;
  }

  List<SetResult> resultsFor(int stepIndex) =>
      List.unmodifiable(_results[_checkedIndex(stepIndex)]);

  /// Czy wszystkie serie tego kroku są już zapisane.
  bool isStepComplete(int stepIndex) {
    final step = workout.steps[_checkedIndex(stepIndex)];
    return step.recordsResults && step.exercise.isComplete(_results[stepIndex]);
  }

  /// Krok, do którego prowadzi przycisk „Następne”; `null` na końcu treningu.
  ///
  /// W superserii ćwiczenia robi się na zmianę, więc po zapisaniu serii
  /// następne jest kolejne niedokończone ćwiczenie z tej samej superserii.
  int? nextStepAfter(int stepIndex) {
    final steps = workout.steps;
    int? orEnd(int index) => index < steps.length ? index : null;

    // Bez żadnej serii użytkownik tylko przegląda trening.
    if (_results[_checkedIndex(stepIndex)].isEmpty) return orEnd(stepIndex + 1);
    final block = workout.blockAt(stepIndex);
    final size = block.end - block.start;
    for (var offset = 1; offset < size; offset++) {
      final other = block.start + (stepIndex - block.start + offset) % size;
      if (!isStepComplete(other)) return other;
    }
    return orEnd(block.end);
  }

  /// Ćwiczenie, w którym robi się następną serię po zapisaniu serii w kroku
  /// [stepIndex]; `null`, gdy to była ostatnia.
  ///
  /// Najpierw drugie ćwiczenie z superserii, potem pozostałe serie tego samego,
  /// a na końcu następne ćwiczenie.
  int? stepAfterSet(int stepIndex) {
    // Najpierw druga strona tej samej serii.
    if (pendingSide(stepIndex) != null) return stepIndex;
    final next = nextStepAfter(stepIndex);
    final block = workout.blockAt(stepIndex);
    final staysInBlock = next != null && next < block.end;
    return staysInBlock || isStepComplete(stepIndex) ? next : stepIndex;
  }

  void logSet(int stepIndex, SetResult result) {
    _requireActive();
    final step = workout.steps[_checkedIndex(stepIndex)];
    if (!step.recordsResults) {
      throw SessionStateException(
        tr(
          'W rozgrzewce nie zapisuje się serii.',
          'Sets are not recorded in the warm-up.',
        ),
      );
    }
    if (isStepComplete(stepIndex)) {
      throw SessionStateException(
        tr(
          '${step.exercise.name}: wszystkie serie są już zapisane.',
          '${step.exercise.name}: all sets are already saved.',
        ),
      );
    }
    final exercise = step.exercise;
    exercise.checkResult(result);
    final pending = pendingSide(stepIndex);
    if (pending != null && result.side != pending) {
      throw SessionStateException(
        tr(
          '${exercise.name}: teraz kolej na ${pending.accusative} stronę.',
          '${exercise.name}: now it is time for the '
              '${pending.accusative} side.',
        ),
      );
    }
    final solo = soloSide(stepIndex);
    if (solo != null && result.side != solo) {
      throw SessionStateException(
        tr(
          '${exercise.name}: zostały serie już tylko na ${solo.accusative} '
              'stronę.',
          '${exercise.name}: only sets for the ${solo.accusative} side are '
              'left.',
        ),
      );
    }
    final start = solo ?? exercise.startSide;
    if (pending == null && start != null && result.side != start) {
      throw SessionStateException(
        tr(
          '${exercise.name}: plan każe zaczynać od ${start.genitive} strony.',
          '${exercise.name}: the plan says to start with the '
              '${start.genitive} side.',
        ),
      );
    }
    _results[stepIndex].add(result);
  }

  /// Usuwa ostatni wynik, np. po pomyłce, i zwraca go do poprawienia.
  /// W ćwiczeniu jednostronnym usuwa jedną stronę.
  SetResult undoLastSet(int stepIndex) {
    _requireActive();
    final results = _results[_checkedIndex(stepIndex)];
    if (results.isEmpty) {
      throw SessionStateException(
        tr('Nie ma serii do cofnięcia.', 'There is no set to undo.'),
      );
    }
    final removed = results.removeLast();
    if (removed is EnduranceResult) {
      // Odcinki są zrobione, poprawia się tylko to, co wpisano na koniec.
      _runs[stepIndex] = ProtocolRun.restored(
        _enduranceAt(stepIndex).protocol.steps,
        startedAt: removed.startedAt,
        laps: removed.laps,
      );
    }
    return removed;
  }

  /// Ciężar docelowy podany przez użytkownika; `null`, gdy go nie podał.
  double? targetWeightFor(int stepIndex) =>
      _targetWeights[_checkedIndex(stepIndex)];

  /// Ustawia ciężar docelowy ćwiczenia; `null` usuwa go.
  void setTargetWeight(int stepIndex, double? kilograms) {
    _requireActive();
    final exercise = workout.steps[_checkedIndex(stepIndex)].exercise;
    if (!exercise.usesTargetWeight) {
      throw SessionStateException(
        tr(
          '${exercise.name}: żadna seria nie liczy się z ciężaru docelowego.',
          '${exercise.name}: no set is based on the target weight.',
        ),
      );
    }
    if (kilograms == null) {
      _targetWeights.remove(stepIndex);
      return;
    }
    // Zgłosi błąd, jeśli z tego ciężaru nie da się wyliczyć serii.
    final usesBodyweight = exercise.usesBodyweight;
    switch (exercise.rampUp) {
      case final rampUp?:
        rampUp.checkTarget(kilograms, usesBodyweight: usesBodyweight);
      case null:
        checkTargetWeight(kilograms, usesBodyweight: usesBodyweight);
    }
    _targetWeights[stepIndex] = roundWeight(kilograms);
  }

  bool isRampSetDone(int stepIndex, int setIndex) =>
      _doneRampSets[_checkedIndex(stepIndex)]?.contains(setIndex) ?? false;

  /// Odhacza serię rozgrzewkową albo cofa odhaczenie. Serie rozgrzewkowe nie
  /// mają wyników i nie trafiają do historii.
  void toggleRampSet(int stepIndex, int setIndex) {
    _requireActive();
    if (setIndex < 0 || setIndex >= _rampUpOf(stepIndex).sets.length) {
      throw SessionStateException(
        tr(
          'Nie ma serii rozgrzewkowej numer ${setIndex + 1}.',
          'There is no warm-up set number ${setIndex + 1}.',
        ),
      );
    }
    final done = _doneRampSets.putIfAbsent(stepIndex, () => {});
    if (!done.remove(setIndex)) done.add(setIndex);
  }

  RampUp _rampUpOf(int stepIndex) {
    final exercise = workout.steps[_checkedIndex(stepIndex)].exercise;
    return exercise.rampUp ??
        (throw SessionStateException(
          tr(
            '${exercise.name}: brak serii rozgrzewkowych w planie.',
            '${exercise.name}: the plan has no warm-up sets.',
          ),
        ));
  }

  /// Kończy trening i zwraca wpis do historii. Pominięte ćwiczenia nie
  /// trafiają do wpisu.
  ///
  /// Zegar telefonu może się w trakcie cofnąć, np. po zmianie strefy albo
  /// ręcznym ustawieniu. Trening ma wtedy czas zero, ale daje się zapisać.
  ///
  /// Protokół, którego wyniku ćwiczący nie zapisał, trafia do wpisu
  /// z samymi odcinkami, bez prędkości i RPE.
  CompletedWorkout finish(DateTime finishedAt) {
    _requireActive();
    _logUnsavedRuns(finishedAt);
    if (!hasResults) {
      throw SessionStateException(
        tr(
          'Zapisz przynajmniej jedną serię, żeby zakończyć trening.',
          'Save at least one set to finish the workout.',
        ),
      );
    }
    final completed = CompletedWorkout(
      workoutName: workout.name,
      startedAt: startedAt,
      finishedAt: finishedAt.isBefore(startedAt) ? startedAt : finishedAt,
      bodyWeightKg: _bodyWeightKg,
      variant: variant,
      origin: origin,
      logs: [
        for (final (index, results) in _results.indexed)
          if (results.isNotEmpty)
            ExerciseLog(
              exerciseName: workout.steps[index].exercise.name,
              results: results,
              exercise: workout.steps[index].exercise,
              relief: switch (_reliefs[index]) {
                final relief? when relief.wasTaken(results) => relief.reduction,
                _ => null,
              },
            ),
      ],
    );
    _isFinished = true;
    return completed;
  }

  void _logUnsavedRuns(DateTime now) {
    for (final MapEntry(key: index, value: run) in _runs.entries) {
      if (_results[index].isNotEmpty) continue;
      run.finish(now);
      if (run.laps.isEmpty) continue;
      _results[index].add(
        EnduranceResult(startedAt: run.startedAt, laps: run.laps),
      );
    }
  }

  void _requireActive() {
    if (_isFinished) {
      throw SessionStateException(
        tr(
          'Ten trening jest już zakończony.',
          'This workout is already finished.',
        ),
      );
    }
  }

  int _checkedIndex(int stepIndex) {
    if (stepIndex < 0 || stepIndex >= workout.steps.length) {
      throw SessionStateException(
        tr(
          'Nie ma ćwiczenia numer ${stepIndex + 1}.',
          'There is no exercise number ${stepIndex + 1}.',
        ),
      );
    }
    return stepIndex;
  }
}
