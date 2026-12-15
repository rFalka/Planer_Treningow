import 'completed_workout.dart';
import 'errors.dart';
import 'set_result.dart';
import 'workout.dart';

/// Trening w trakcie wykonywania.
///
/// Wyniki są prywatne i zmieniają się tylko przez [logSet] i [undoLastSet],
/// które pilnują reguł: nie ma wyników w rozgrzewce, serii ponad plan ani
/// zmian po zakończeniu.
class WorkoutSession {
  WorkoutSession({required this.workout, required this.startedAt})
    : _results = [for (final _ in workout.steps) <SetResult>[]];

  final Workout workout;
  final DateTime startedAt;

  /// Wyniki kolejnych kroków, w kolejności [Workout.steps].
  final List<List<SetResult>> _results;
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
