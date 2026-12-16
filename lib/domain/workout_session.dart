import 'completed_workout.dart';
import 'errors.dart';
import 'ramp_up.dart';
import 'set_result.dart';
import 'workout.dart';

/// Trening w trakcie wykonywania.
///
/// Wyniki są prywatne i zmieniają się tylko przez [logSet] i [undoLastSet],
/// które pilnują reguł: nie ma wyników w rozgrzewce, serii ponad plan ani
/// zmian po zakończeniu.
class WorkoutSession {
  WorkoutSession({required this.workout, required this.startedAt})
    : _results = [for (final _ in workout.steps) <SetResult>[]] {
    if (!workout.canStart) {
      throw SessionStateException(
        '${workout.name}: dodaj co najmniej 1 ćwiczenie główne.',
      );
    }
  }

  final Workout workout;
  final DateTime startedAt;

  /// Wyniki kolejnych kroków, w kolejności [Workout.steps].
  final List<List<SetResult>> _results;

  /// Ciężary docelowe, od których liczy się serie rozgrzewkowe, i numery
  /// odhaczonych serii rozgrzewkowych. Kluczem jest numer kroku.
  final Map<int, double> _targetWeights = {};
  final Map<int, Set<int>> _doneRampSets = {};
  bool _isFinished = false;

  bool get isFinished => _isFinished;

  int get completedSets =>
      _results.fold(0, (sum, results) => sum + results.length);

  List<SetResult> resultsFor(int stepIndex) =>
      List.unmodifiable(_results[_checkedIndex(stepIndex)]);

  /// Czy wszystkie serie tego kroku są już zapisane.
  bool isStepComplete(int stepIndex) {
    final step = workout.steps[_checkedIndex(stepIndex)];
    return step.recordsResults &&
        _results[stepIndex].length >= step.exercise.sets;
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
    final next = nextStepAfter(stepIndex);
    final block = workout.blockAt(stepIndex);
    final staysInBlock = next != null && next < block.end;
    return staysInBlock || isStepComplete(stepIndex) ? next : stepIndex;
  }

  void logSet(int stepIndex, SetResult result) {
    _requireActive();
    final step = workout.steps[_checkedIndex(stepIndex)];
    if (!step.recordsResults) {
      throw const SessionStateException('W rozgrzewce nie zapisuje się serii.');
    }
    if (isStepComplete(stepIndex)) {
      throw SessionStateException(
        '${step.exercise.name}: wszystkie serie są już zapisane.',
      );
    }
    step.exercise.checkResult(result);
    _results[stepIndex].add(result);
  }

  /// Usuwa ostatnią serię, np. po pomyłce, i zwraca ją do poprawienia.
  SetResult undoLastSet(int stepIndex) {
    _requireActive();
    final results = _results[_checkedIndex(stepIndex)];
    if (results.isEmpty) {
      throw const SessionStateException('Nie ma serii do cofnięcia.');
    }
    return results.removeLast();
  }

  /// Ciężar docelowy podany przez użytkownika; `null`, gdy go nie podał.
  double? targetWeightFor(int stepIndex) =>
      _targetWeights[_checkedIndex(stepIndex)];

  /// Ustawia ciężar docelowy ćwiczenia; `null` usuwa go.
  void setTargetWeight(int stepIndex, double? kilograms) {
    _requireActive();
    final rampUp = _rampUpOf(stepIndex);
    if (kilograms == null) {
      _targetWeights.remove(stepIndex);
      return;
    }
    // Zgłosi błąd, jeśli z tego ciężaru nie da się wyliczyć serii.
    rampUp.weightsFor(kilograms);
    _targetWeights[stepIndex] = kilograms;
  }

  bool isRampSetDone(int stepIndex, int setIndex) =>
      _doneRampSets[_checkedIndex(stepIndex)]?.contains(setIndex) ?? false;

  /// Odhacza serię rozgrzewkową albo cofa odhaczenie. Serie rozgrzewkowe nie
  /// mają wyników i nie trafiają do historii.
  void toggleRampSet(int stepIndex, int setIndex) {
    _requireActive();
    if (setIndex < 0 || setIndex >= _rampUpOf(stepIndex).sets.length) {
      throw SessionStateException(
        'Nie ma serii rozgrzewkowej numer ${setIndex + 1}.',
      );
    }
    final done = _doneRampSets.putIfAbsent(stepIndex, () => {});
    if (!done.remove(setIndex)) done.add(setIndex);
  }

  RampUp _rampUpOf(int stepIndex) {
    final exercise = workout.steps[_checkedIndex(stepIndex)].exercise;
    return exercise.rampUp ??
        (throw SessionStateException(
          '${exercise.name}: brak serii rozgrzewkowych w planie.',
        ));
  }

  /// Kończy trening i zwraca wpis do historii. Pominięte ćwiczenia nie
  /// trafiają do wpisu.
  CompletedWorkout finish(DateTime finishedAt) {
    _requireActive();
    if (completedSets == 0) {
      throw const SessionStateException(
        'Zapisz przynajmniej jedną serię, żeby zakończyć trening.',
      );
    }
    final completed = CompletedWorkout(
      workoutName: workout.name,
      startedAt: startedAt,
      finishedAt: finishedAt,
      logs: [
        for (final (index, results) in _results.indexed)
          if (results.isNotEmpty)
            ExerciseLog(
              exerciseName: workout.steps[index].exercise.name,
              results: results,
            ),
      ],
    );
    _isFinished = true;
    return completed;
  }

  void _requireActive() {
    if (_isFinished) {
      throw const SessionStateException('Ten trening jest już zakończony.');
    }
  }

  int _checkedIndex(int stepIndex) {
    if (stepIndex < 0 || stepIndex >= workout.steps.length) {
      throw SessionStateException('Nie ma ćwiczenia numer ${stepIndex + 1}.');
    }
    return stepIndex;
  }
}
