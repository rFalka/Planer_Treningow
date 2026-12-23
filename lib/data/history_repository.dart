import 'dart:async';

import '../domain/workout_origin.dart';
import '../domain/completed_workout.dart';
import '../domain/endurance_result.dart';
import '../domain/errors.dart';
import '../domain/language.dart';
import '../domain/set_result.dart';
import '../domain/split_set_result.dart';
import 'endurance_json.dart';
import 'heart_rate_json.dart';
import 'json_fields.dart';
import 'json_store.dart';
import 'plan_json.dart';
import 'session_json.dart';
import '../domain/workout_variant.dart';

export 'session_json.dart' show SavedSession;

/// Historia ukończonych treningów.
abstract interface class HistoryRepository implements DamageReport {
  /// Zdarzenie po każdej zmianie listy ukończonych treningów, żeby ekrany
  /// pod spodem, np. prognoza na test, mogły się odświeżyć.
  Stream<void> get changes;

  /// Wszystkie treningi, od najnowszego.
  Future<List<CompletedWorkout>> loadAll();

  /// Dodaje trening albo zastępuje wpis o tej samej godzinie rozpoczęcia,
  /// np. po dopisaniu komentarza.
  Future<void> add(CompletedWorkout workout);

  /// Usuwa trening z historii, np. zapisany przez pomyłkę.
  Future<void> remove(CompletedWorkout workout);

  /// Trening w toku zapisany na wypadek zamknięcia aplikacji; `null`, gdy go
  /// nie ma. Uszkodzony zapis zgłasza raz i usuwa, żeby nie wracał przy
  /// każdym starcie.
  Future<SavedSession?> loadUnfinished();

  /// Zastępuje poprzednio zapisany trening w toku.
  Future<void> saveUnfinished(SavedSession saved);

  /// Usuwa trening w toku, np. po jego zakończeniu.
  Future<void> discardUnfinished();
}

/// Historia zapisana w [JsonStore]: w plikach albo w bazie przeglądarki.
///
/// Trening w toku leży w osobnym miejscu zapisu, żeby nie trafił do listy
/// ukończonych.
class StoredHistoryRepository implements HistoryRepository {
  StoredHistoryRepository(this._store, {required this._unfinished});

  final JsonStore _store;
  final JsonStore _unfinished;
  final _changes = StreamController<void>.broadcast();

  @override
  Stream<void> get changes => _changes.stream;

  static const _unfinishedName = 'trening';

  @override
  Future<List<CompletedWorkout>> loadAll() async {
    final workouts = await _store.readSound(completedWorkoutFromJson);
    return workouts..sort((a, b) => b.startedAt.compareTo(a.startedAt));
  }

  @override
  Future<void> add(CompletedWorkout workout) async {
    await _store.write(_fileName(workout), completedWorkoutToJson(workout));
    _changes.add(null);
  }

  @override
  Future<void> remove(CompletedWorkout workout) async {
    await _store.delete(_fileName(workout));
    _changes.add(null);
  }

  @override
  Future<List<DamagedEntry>> loadDamaged() =>
      _store.findDamaged(completedWorkoutFromJson);

  @override
  Future<void> deleteDamaged(DamagedEntry entry) => _store.delete(entry.name);

  static String _fileName(CompletedWorkout workout) =>
      'trening-${workout.startedAt.millisecondsSinceEpoch}';

  @override
  Future<SavedSession?> loadUnfinished() async {
    DamagedEntry? damaged;
    final saved = await _unfinished.readAll(
      sessionFromJson,
      onDamaged: (entry) => damaged = entry,
    );
    if (damaged case final entry?) {
      await _unfinished.delete(entry.name);
      throw entry.error;
    }
    return saved.firstOrNull;
  }

  @override
  Future<void> saveUnfinished(SavedSession saved) =>
      _unfinished.write(_unfinishedName, sessionToJson(saved));

  @override
  Future<void> discardUnfinished() => _unfinished.delete(_unfinishedName);
}

/// Bez [withNotes] pomija uwagi do ćwiczeń, które w kodzie z wynikami
/// zajęłyby najwięcej miejsca, a trener ma je w planie.
Map<String, Object?> completedWorkoutToJson(
  CompletedWorkout workout, {
  bool withNotes = true,
}) => {
  'workoutName': workout.workoutName,
  'startedAt': workout.startedAt.toUtc().toIso8601String(),
  'finishedAt': workout.finishedAt.toUtc().toIso8601String(),
  'bodyWeightKg': ?workout.bodyWeightKg,
  'variant': ?workout.variant?.name,
  'assigned': ?originToJson(workout.origin),
  if (workout.comment.isNotEmpty) 'comment': workout.comment,
  if (workout.heartRate case final track?) 'heartRate': heartRateToJson(track),
  'logs': [
    for (final log in workout.logs)
      {
        'exerciseName': log.exerciseName,
        'results': [for (final result in log.results) setResultToJson(result)],
        if (log.exercise case final exercise?)
          'exercise': {
            for (final MapEntry(:key, :value) in exerciseToJson(
              exercise,
            ).entries)
              if (withNotes || key != 'notes') key: value,
          },
        'relief': ?log.relief,
      },
  ],
};

Map<String, Object?>? originToJson(WorkoutOrigin? origin) => switch (origin) {
  final origin? => {
    'planId': origin.planId,
    'planName': origin.planName,
    'workout': origin.workoutName,
    if (origin.trainer == null)
      'own': true
    else if (origin.trainer!.isNotEmpty)
      'trainer': origin.trainer,
    'week': ?origin.week,
  },
  null => null,
};

WorkoutOrigin? originFromFields(JsonFields? fields) => switch (fields) {
  final fields? => WorkoutOrigin(
    planId: fields.text('planId'),
    planName: fields.text('planName'),
    workoutName: fields.text('workout'),
    // Do wersji 0.3.3 zapisywały się tylko treningi z planów trenera.
    trainer: fields.flag('own') ? null : fields.optionalText('trainer') ?? '',
    week: fields.optionalNumber('week'),
  ),
  null => null,
};

Map<String, Object?> setResultToJson(SetResult result) => {
  'measure': result.measure.name,
  'value': result.value,
  if (result.weightKg != null) 'weightKg': result.weightKg,
  if (result.reserve != null) 'reserve': result.reserve,
  if (result.toFailure) 'amrap': true,
  'side': ?result.side?.name,
  if (result is EnduranceResult) 'endurance': enduranceResultToJson(result),
  if (result is SplitSetResult) ..._partsToJson(result.parts),
};

/// Części serii; ciężary osobno tylko wtedy, gdy się zmieniały, jak w drop
/// secie.
Map<String, Object?> _partsToJson(List<SetPart> parts) => {
  'parts': [for (final part in parts) part.value],
  if (parts.any((part) => part.weightKg != parts.first.weightKg))
    'partWeights': [for (final part in parts) part.weightKg ?? 0],
};

CompletedWorkout completedWorkoutFromJson(Object? json) {
  final fields = JsonFields.of(json);
  return CompletedWorkout(
    workoutName: fields.text('workoutName'),
    startedAt: fields.dateTime('startedAt'),
    finishedAt: fields.dateTime('finishedAt'),
    bodyWeightKg: fields.optionalDecimal('bodyWeightKg'),
    variant: variantFromJson(fields),
    origin: originFromFields(fields.optionalObject('assigned')),
    comment: fields.optionalText('comment') ?? '',
    heartRate: heartRateFrom(fields.optionalObject('heartRate')),
    logs: [
      for (final log in fields.objects('logs'))
        ExerciseLog(
          exerciseName: log.text('exerciseName'),
          results: log.objects('results').map(setResultFrom).toList(),
          exercise: switch (log.optionalObject('exercise')) {
            final fields? => exerciseFromFields(fields),
            null => null,
          },
          relief: log.optionalDecimal('relief'),
        ),
    ],
  );
}

SetResult setResultFrom(JsonFields fields) {
  if (fields.optionalObject('endurance') case final endurance?) {
    return enduranceResultFrom(endurance);
  }
  final name = fields.text('measure');
  final measure = Measure.values.asNameMap()[name];
  if (measure == null) {
    throw StorageException(
      tr('Nieznany rodzaj pomiaru „$name”.', 'Unknown measure “$name”.'),
    );
  }
  if (fields.has('parts')) return _splitResultFrom(fields, measure);
  return SetResult(
    measure: measure,
    value: fields.number('value'),
    weightKg: fields.optionalDecimal('weightKg'),
    reserve: fields.optionalNumber('reserve'),
    side: sideFromJson(fields.optionalText('side')),
    toFailure: fields.flag('amrap'),
  );
}

SplitSetResult _splitResultFrom(JsonFields fields, Measure measure) {
  final values = fields.list<int>('parts');
  final weights = fields.list<num>('partWeights');
  final weight = fields.optionalDecimal('weightKg');
  return SplitSetResult(
    measure: measure,
    reserve: fields.optionalNumber('reserve'),
    side: sideFromJson(fields.optionalText('side')),
    parts: [
      for (final (index, value) in values.indexed)
        (
          value: value,
          weightKg: weights.elementAtOrNull(index)?.toDouble() ?? weight,
        ),
    ],
  );
}

/// Odmiana treningu z pliku. Wersja 0.2.2 zapisywała lżejszy tydzień jako
/// `lighter: true`; nieznana nazwa z nowszej wersji to zwykły trening.
WorkoutVariant? variantFromJson(JsonFields fields) =>
    WorkoutVariant.values.asNameMap()[fields.optionalText('variant')] ??
    (fields.flag('lighter') ? WorkoutVariant.lighter : null);
