import 'dart:convert';
import 'dart:io';

import '../domain/completed_workout.dart';
import '../domain/errors.dart';
import '../domain/set_result.dart';
import 'json_fields.dart';

/// Historia ukończonych treningów.
abstract interface class HistoryRepository {
  /// Wszystkie treningi, od najnowszego.
  Future<List<CompletedWorkout>> loadAll();

  Future<void> add(CompletedWorkout workout);
}

/// Historia na dysku urządzenia, jeden plik JSON na trening.
///
/// Osobne pliki sprawiają, że zapis nowego treningu nie dotyka starszych,
/// więc przerwany zapis nie może ich uszkodzić.
class FileHistoryRepository implements HistoryRepository {
  const FileHistoryRepository(this._openDirectory);

  /// Katalog podaje się jako funkcję, bo system udostępnia go asynchronicznie.
  final Future<Directory> Function() _openDirectory;

  static const _extension = '.json';

  @override
  Future<List<CompletedWorkout>> loadAll() async {
    try {
      final directory = await _openDirectory();
      if (!directory.existsSync()) return [];
      final files = await directory
          .list()
          .where((entry) => entry is File && entry.path.endsWith(_extension))
          .cast<File>()
          .toList();
      final workouts = await Future.wait(files.map(_read));
      return workouts..sort((a, b) => b.startedAt.compareTo(a.startedAt));
    } on FileSystemException catch (error) {
      throw StorageException('Nie udało się odczytać historii.', cause: error);
    }
  }

  @override
  Future<void> add(CompletedWorkout workout) async {
    try {
      final directory = await _openDirectory();
      await directory.create(recursive: true);
      final id = workout.startedAt.millisecondsSinceEpoch;
      final path = '${directory.path}/trening-$id$_extension';
      // Najpierw plik tymczasowy, potem zmiana nazwy: w historii nigdy nie
      // pojawi się plik zapisany do połowy.
      final temporary = File('$path.tmp');
      await temporary.writeAsString(
        jsonEncode(completedWorkoutToJson(workout)),
        flush: true,
      );
      await temporary.rename(path);
    } on FileSystemException catch (error) {
      throw StorageException('Nie udało się zapisać treningu.', cause: error);
    }
  }

  Future<CompletedWorkout> _read(File file) async {
    try {
      return completedWorkoutFromJson(jsonDecode(await file.readAsString()));
    } on FormatException catch (error) {
      throw StorageException(
        'Plik historii jest uszkodzony: ${file.path}',
        cause: error,
      );
    } on AppException catch (error) {
      throw StorageException(
        'Plik historii ${file.path}: ${error.message}',
        cause: error,
      );
    }
  }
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
