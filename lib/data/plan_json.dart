import '../domain/errors.dart';
import '../domain/exercise.dart';
import '../domain/int_range.dart';
import '../domain/language.dart';
import '../domain/ramp_up.dart';
import '../domain/set_result.dart';
import '../domain/tempo.dart';
import '../domain/weekday.dart';
import '../domain/workout.dart';
import 'json_fields.dart';
import 'test_json.dart';

Map<String, Object?> planToJson(TrainingPlan plan) => {
  'id': plan.id,
  'name': plan.name,
  if (plan.description.isNotEmpty) 'description': plan.description,
  'workouts': [for (final workout in plan.workouts) workoutToJson(workout)],
  if (!plan.assistantEnabled) 'assistant': false,
  if (plan.tests.isNotEmpty)
    'tests': [for (final test in plan.tests) testDayToJson(test)],
  if (plan.source case final source?)
    'source': {
      'originId': source.originId,
      'sharedAt': source.sharedAt.toUtc().toIso8601String(),
      if (source.author.isNotEmpty) 'author': source.author,
    },
};

Map<String, Object?> workoutToJson(Workout workout) => {
  'name': workout.name,
  if (workout.description.isNotEmpty) 'description': workout.description,
  // Zapisuje się także brak dnia, żeby odróżnić go od zapisu sprzed 0.3.3.
  'day': workout.day?.name,
  'warmUp': [
    for (final exercise in workout.exercisesIn(WorkoutPhase.warmUp))
      exerciseToJson(exercise),
  ],
  'main': [
    for (final exercise in workout.exercisesIn(WorkoutPhase.main))
      exerciseToJson(exercise),
  ],
};

/// Zapisuje tylko to, co plan podaje. Pominięte pola mają przy odczycie
/// wartości domyślne.
Map<String, Object?> exerciseToJson(Exercise exercise) => {
  ...switch (exercise) {
    StrengthExercise(
      :final reps,
      :final tempo,
      :final rampUp,
      :final progression,
    ) =>
      {
        'type': 'strength',
        'reps': _rangeToText(reps),
        'tempo': ?tempo?.toString(),
        'rampUp': ?rampUp?.toString(),
        'barKg': ?rampUp?.barKg,
        if (progression != ProgressionMode.auto)
          'progression': progression.name,
      },
    TimedExercise(:final duration) => {
      'type': 'timed',
      'seconds': duration.inSeconds,
    },
    DistanceExercise(:final lengths, :final lengthMeters, :final movement) => {
      'type': 'distance',
      'lengths': _rangeToText(lengths),
      'lengthMeters': lengthMeters,
      'movement': ?movement,
    },
  },
  'name': exercise.name,
  'sets': exercise.sets,
  if (exercise.hasRest) 'restSeconds': exercise.rest.inSeconds,
  if (exercise.hasSideRest) 'sideRestSeconds': exercise.sideRest.inSeconds,
  if (exercise.perSide) 'perSide': true,
  'startSide': ?exercise.startSide?.name,
  if (exercise.tracksWeight) 'weight': true,
  if (exercise.usesBodyweight) 'bodyweight': true,
  if (exercise.tracksWeight &&
      exercise.weightStepKg != Exercise.defaultWeightStepKg)
    'weightStepKg': exercise.weightStepKg,
  if (exercise.reserveTargets.isNotEmpty) 'reserve': exercise.reserveTargets,
  if (exercise.hasAmrap) 'amrap': exercise.amrapSets.toList()..sort(),
  if (exercise.isIsolation) 'isolation': true,
  'group': ?exercise.group,
  if (exercise.notes.isNotEmpty) 'notes': exercise.notes,
};

/// Strona zapisana nazwą; nieznana nazwa to uszkodzony plik.
Side? sideFromJson(String? name) {
  if (name == null) return null;
  return Side.values.asNameMap()[name] ??
      (throw StorageException(
        tr('Nieznana strona „$name”.', 'Unknown side “$name”.'),
      ));
}

String _rangeToText(IntRange range) =>
    range.min == range.max ? '${range.min}' : '${range.min}-${range.max}';

TrainingPlan planFromJson(Object? json) => planFromFields(JsonFields.of(json));

TrainingPlan planFromFields(JsonFields fields) {
  return TrainingPlan(
    id: fields.text('id'),
    name: fields.text('name'),
    description: fields.optionalText('description') ?? '',
    workouts: fields.objects('workouts').map(workoutFromFields).toList(),
    assistantEnabled: fields.optionalFlag('assistant') ?? true,
    tests: [
      for (final test in fields.objects('tests')) ?testDayFromFields(test),
    ],
    source: switch (fields.optionalObject('source')) {
      final source? => PlanSource(
        originId: source.text('originId'),
        sharedAt: source.dateTime('sharedAt'),
        author: source.optionalText('author') ?? '',
      ),
      null => null,
    },
  );
}

Workout workoutFromFields(JsonFields fields) {
  final name = fields.text('name');
  final description = fields.optionalText('description') ?? '';
  // Przed wersją 0.3.3 dzień wpisywało się jako opis albo nazwę treningu.
  final dayInDescription = fields.has('day')
      ? null
      : Weekday.named(description);
  return Workout(
    name: name,
    description: dayInDescription == null ? description : '',
    day: fields.has('day')
        ? Weekday.values.asNameMap()[fields.optionalText('day')]
        : dayInDescription ?? Weekday.named(name),
    warmUp: fields.objects('warmUp').map(exerciseFromFields).toList(),
    mainExercises: fields.objects('main').map(exerciseFromFields).toList(),
  );
}

Exercise exerciseFromFields(JsonFields fields) {
  final name = fields.text('name');
  final sets = fields.optionalNumber('sets') ?? 1;
  final rest = Duration(seconds: fields.optionalNumber('restSeconds') ?? 0);
  final sideRest = Duration(
    seconds: fields.optionalNumber('sideRestSeconds') ?? 0,
  );
  final perSide = fields.flag('perSide');
  final startSide = sideFromJson(fields.optionalText('startSide'));
  final tracksWeight = fields.flag('weight');
  final usesBodyweight = fields.flag('bodyweight');
  final weightStepKg =
      fields.optionalDecimal('weightStepKg') ?? Exercise.defaultWeightStepKg;
  final reserveTargets = fields.list<int>('reserve');
  final amrapSets = fields.list<int>('amrap').toSet();
  final isIsolation = fields.flag('isolation');
  final group = fields.optionalText('group');
  final notes = fields.list<String>('notes');

  switch (fields.text('type')) {
    case 'strength':
      final tempo = fields.optionalText('tempo');
      final rampUp = fields.optionalText('rampUp');
      return StrengthExercise(
        name: name,
        reps: IntRange.parse(fields.text('reps')),
        tempo: tempo == null ? null : Tempo.parse(tempo),
        rampUp: rampUp == null
            ? null
            : RampUp.parse(rampUp, barKg: fields.optionalDecimal('barKg')),
        // Nieznany tryb z nowszej wersji aplikacji działa jak automatyczny.
        progression:
            ProgressionMode.values.asNameMap()[fields.optionalText(
              'progression',
            )] ??
            ProgressionMode.auto,
        sets: sets,
        rest: rest,
        sideRest: sideRest,
        perSide: perSide,
        startSide: startSide,
        tracksWeight: tracksWeight,
        usesBodyweight: usesBodyweight,
        weightStepKg: weightStepKg,
        reserveTargets: reserveTargets,
        amrapSets: amrapSets,
        isIsolation: isIsolation,
        group: group,
        notes: notes,
      );
    case 'timed':
      return TimedExercise(
        name: name,
        duration: Duration(seconds: fields.number('seconds')),
        sets: sets,
        rest: rest,
        sideRest: sideRest,
        perSide: perSide,
        startSide: startSide,
        tracksWeight: tracksWeight,
        usesBodyweight: usesBodyweight,
        weightStepKg: weightStepKg,
        reserveTargets: reserveTargets,
        amrapSets: amrapSets,
        isIsolation: isIsolation,
        group: group,
        notes: notes,
      );
    case 'distance':
      return DistanceExercise(
        name: name,
        lengths: IntRange.parse(fields.text('lengths')),
        lengthMeters: fields.number('lengthMeters'),
        movement: fields.optionalText('movement'),
        sets: sets,
        rest: rest,
        sideRest: sideRest,
        perSide: perSide,
        startSide: startSide,
        tracksWeight: tracksWeight,
        usesBodyweight: usesBodyweight,
        weightStepKg: weightStepKg,
        reserveTargets: reserveTargets,
        amrapSets: amrapSets,
        isIsolation: isIsolation,
        group: group,
        notes: notes,
      );
    case final type:
      throw StorageException(
        tr(
          '$name: nieznany typ ćwiczenia „$type”.',
          '$name: unknown exercise type “$type”.',
        ),
      );
  }
}
