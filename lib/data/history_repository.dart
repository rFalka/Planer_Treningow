import '../domain/completed_workout.dart';
import '../domain/errors.dart';
import '../domain/set_result.dart';
import 'json_fields.dart';
import 'json_file_store.dart';

/// Historia ukończonych treningów.
abstract interface class HistoryRepository {
  /// Wszystkie treningi, od najnowszego.
  Future<List<CompletedWorkout>> loadAll();

  Future<void> add(CompletedWorkout workout);
}

/// Historia na dysku urządzenia.
class FileHistoryRepository implements HistoryRepository {
  const FileHistoryRepository(this._store);

  final JsonFileStore _store;

  @override
  Future<List<CompletedWorkout>> loadAll() async {
    final workouts = await _store.readAll(completedWorkoutFromJson);
    return workouts..sort((a, b) => b.startedAt.compareTo(a.startedAt));
  }

  @override
  Future<void> add(CompletedWorkout workout) => _store.write(
    'trening-${workout.startedAt.millisecondsSinceEpoch}',
    completedWorkoutToJson(workout),
  );
}

Map<String, Object?> completedWorkoutToJson(CompletedWorkout workout) => {
  'workoutName': workout.workoutName,
  'startedAt': workout.startedAt.toUtc().toIso8601String(),
  'finishedAt': workout.finishedAt.toUtc().toIso8601String(),
  'logs': [
    for (final log in workout.logs)
      {
        'exerciseName': log.exerciseName,
        'results': [for (final result in log.results) _resultToJson(result)],
      },
  ],
};

Map<String, Object?> _resultToJson(SetResult result) => {
  'measure': result.measure.name,
  'value': result.value,
  if (result.weightKg != null) 'weightKg': result.weightKg,
  if (result.reserve != null) 'reserve': result.reserve,
};

CompletedWorkout completedWorkoutFromJson(Object? json) {
  final fields = JsonFields.of(json);
  return CompletedWorkout(
    workoutName: fields.text('workoutName'),
    startedAt: DateTime.parse(fields.text('startedAt')).toLocal(),
    finishedAt: DateTime.parse(fields.text('finishedAt')).toLocal(),
    logs: [
      for (final log in fields.objects('logs'))
        ExerciseLog(
          exerciseName: log.text('exerciseName'),
          results: log.objects('results').map(_resultFrom).toList(),
        ),
    ],
  );
}

SetResult _resultFrom(JsonFields fields) {
  final name = fields.text('measure');
  final measure = Measure.values.asNameMap()[name];
  if (measure == null) {
    throw StorageException('Nieznany rodzaj pomiaru „$name”.');
  }
  return SetResult(
    measure: measure,
    value: fields.number('value'),
    weightKg: fields.optionalDecimal('weightKg'),
    reserve: fields.optionalNumber('reserve'),
  );
}
