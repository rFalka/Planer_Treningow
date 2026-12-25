import 'dart:math' as math;

import '../domain/endurance_protocol.dart';
import '../domain/errors.dart';
import '../domain/exercise.dart';
import '../domain/int_range.dart';
import '../domain/intensity.dart';
import '../domain/language.dart';
import '../domain/plan_block.dart';
import '../domain/protocol_notation.dart';
import '../domain/ramp_up.dart';
import '../domain/set_pattern/set_pattern.dart';
import '../domain/set_result.dart';
import '../domain/side_sets.dart';
import '../domain/tempo.dart';
import '../domain/week_change.dart';
import '../domain/weekday.dart';
import '../domain/workout.dart';
import '../domain/training_plan.dart';
import 'endurance_json.dart';
import 'json_fields.dart';
import 'technique_json.dart';
import 'test_json.dart';
import 'week_json.dart';

Map<String, Object?> planToJson(TrainingPlan plan) => {
  'id': plan.id,
  'name': plan.name,
  if (plan.description.isNotEmpty) 'description': plan.description,
  // Plan bez tygodni zapisuje się tak jak przed 0.3.4, więc odczyta go też
  // starsza wersja aplikacji.
  if (plan.hasWeeks)
    'blocks': [for (final block in plan.blocks) _blockToJson(block)]
  else
    'workouts': [for (final workout in plan.workouts) workoutToJson(workout)],
  if (!plan.assistantEnabled) 'assistant': false,
  if (plan.fixedTests.isNotEmpty)
    'tests': [for (final test in plan.fixedTests) testDayToJson(test)],
  if (plan.source case final source?)
    'source': {
      'originId': source.originId,
      'sharedAt': source.sharedAt.toUtc().toIso8601String(),
      if (source.author.isNotEmpty) 'author': source.author,
    },
  if (plan.schedule case final schedule?) 'schedule': scheduleToJson(schedule),
};

/// Najstarsza wersja kodu, w której zmieści się [plan]. Tygodnie bloku
/// dodała, tak jak trening wytrzymałościowy, aplikacja 0.3.4.
int codeVersionOf(TrainingPlan plan) => [
  if (plan.hasWeeks) 2 else 1,
  for (final workout in plan.workouts)
    for (final step in workout.steps) codeVersionFor(step.exercise),
].reduce(math.max);

/// Najstarsza wersja kodu z [exercise] w planie albo w wynikach. Starsza
/// aplikacja prosi wtedy o aktualizację, zamiast po cichu coś pominąć.
/// Różną liczbę serii na stronę i techniki dodała wersja 0.3.7, a przerwy
/// między elementami, zmienne tempo, nowe miary intensywności i stały ciężar
/// serii rozgrzewkowych 0.4.0. Piramidę i sumę powtórzeń dodała 0.5.0.
int codeVersionFor(Exercise exercise) {
  if (exercise is RepTotalExercise) return 5;
  if (exercise is StrengthExercise && exercise.pattern is Pyramid) return 5;
  if (_isFrom040(exercise)) return 4;
  final hasSideSets =
      exercise.sideSets != null ||
      exercise.changes.any((change) => change.sideSets != null);
  if (hasSideSets || exercise.techniqueName != null) return 3;
  return exercise is EnduranceExercise ? 2 : 1;
}

bool _isFrom040(Exercise exercise) =>
    (exercise.rampUp?.sets.any((set) => set.load is KilogramLoad) ?? false) ||
    exercise is EnduranceExercise &&
        [
          ...exercise.protocol.warmUp,
          ...exercise.protocol.main,
          ...exercise.protocol.coolDown,
          for (final change in exercise.changes) ...?change.intervals,
        ].any(_isPartFrom040);

bool _isPartFrom040(ProtocolPart part) =>
    part is! IntervalPart ||
    part
        .steps(StepRole.work)
        .any(
          (step) => switch (step.intensity) {
            AllOutIntensity() ||
            PerceivedIntensity() ||
            ThresholdIntensity() => true,
            _ => false,
          },
        );

Map<String, Object?> _blockToJson(PlanBlock block) => {
  if (block.name.isNotEmpty) 'name': block.name,
  'weeks': block.weeks,
  if (block.isDeload) 'deload': true,
  'workouts': [for (final workout in block.workouts) workoutToJson(workout)],
  if (block.tests.isNotEmpty)
    'tests': [for (final test in block.tests) blockTestToJson(test)],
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
      :final pattern,
    ) =>
      {
        'type': 'strength',
        'reps': rangeToText(reps),
        'tempo': ?tempo?.toString(),
        'rampUp': ?rampUp?.toString(),
        'barKg': ?rampUp?.barKg,
        if (progression != ProgressionMode.auto)
          'progression': progression.name,
        ...patternToJson(pattern),
      },
    RepTotalExercise(:final total, :final tempo, :final rampUp) => {
      'type': 'repTotal',
      'total': total,
      'tempo': ?tempo?.toString(),
      'rampUp': ?rampUp?.toString(),
      'barKg': ?rampUp?.barKg,
    },
    TimedExercise(:final duration) => {
      'type': 'timed',
      'seconds': duration.inSeconds,
    },
    DistanceExercise(:final lengths, :final lengthMeters, :final movement) => {
      'type': 'distance',
      'lengths': rangeToText(lengths),
      'lengthMeters': lengthMeters,
      'movement': ?movement,
    },
    EnduranceExercise() => enduranceToJson(exercise),
    SpecialExercise(:final technique, :final rampUp) => {
      'type': 'special',
      'technique': techniqueToJson(technique),
      'rampUp': ?rampUp?.toString(),
      'barKg': ?rampUp?.barKg,
    },
  },
  'name': exercise.name,
  'sets': exercise.sets,
  'sideSets': ?_sideSetsToJson(exercise.sideSets),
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
  if (exercise.amrapSets.isNotEmpty)
    'amrap': exercise.amrapSets.toList()..sort(),
  if (exercise.isIsolation) 'isolation': true,
  'group': ?exercise.group,
  if (exercise.notes.isNotEmpty) 'notes': exercise.notes,
  if (exercise.changes.isNotEmpty)
    'changes': [for (final change in exercise.changes) _changeToJson(change)],
};

Map<String, Object?> _changeToJson(WeekChange change) => {
  'fromWeek': change.fromWeek,
  'sets': ?change.sets,
  'sideSets': ?_sideSetsToJson(change.sideSets),
  if (change.range case final range?) 'range': rangeToText(range),
  'seconds': ?change.duration?.inSeconds,
  'reserve': ?change.reserveTargets,
  if (change.amrapSets.isNotEmpty) 'amrap': change.amrapSets.toList()..sort(),
  if (change.intervals case final intervals?)
    'main': partsToText(intervals, isMain: true),
  if (change.technique case final technique?)
    'technique': techniqueToJson(technique),
  ...patternToJson(change.pattern),
  'total': ?change.total,
};

Map<String, int>? _sideSetsToJson(SideSets? sets) => sets == null
    ? null
    : {for (final side in Side.values) side.name: sets.of(side)};

SideSets? _sideSetsFrom(JsonFields fields) =>
    switch (fields.optionalObject('sideSets')) {
      final sets? => SideSets(
        left: sets.number(Side.left.name),
        right: sets.number(Side.right.name),
      ),
      null => null,
    };

WeekChange _changeFromFields(JsonFields fields) => WeekChange(
  fromWeek: fields.number('fromWeek'),
  sets: fields.optionalNumber('sets'),
  sideSets: _sideSetsFrom(fields),
  range: switch (fields.optionalText('range')) {
    final text? => IntRange.parse(text),
    null => null,
  },
  duration: switch (fields.optionalNumber('seconds')) {
    final seconds? => Duration(seconds: seconds),
    null => null,
  },
  reserveTargets: fields.has('reserve') ? fields.list<int>('reserve') : null,
  amrapSets: fields.list<int>('amrap').toSet(),
  intervals: switch (fields.optionalText('main')) {
    final text? => parseProtocolParts(text, isMain: true),
    null => null,
  },
  technique: switch (fields.optionalObject('technique')) {
    final technique? => techniqueFrom(technique),
    null => null,
  },
  pattern: patternFrom(fields),
  total: fields.optionalNumber('total'),
);

/// Strona zapisana nazwą; nieznana nazwa to uszkodzony plik.
Side? sideFromJson(String? name) {
  if (name == null) return null;
  return Side.values.asNameMap()[name] ??
      (throw StorageException(
        tr('Nieznana strona „$name”.', 'Unknown side “$name”.'),
      ));
}

TrainingPlan planFromJson(Object? json) => planFromFields(JsonFields.of(json));

TrainingPlan planFromFields(JsonFields fields) {
  return TrainingPlan(
    id: fields.text('id'),
    name: fields.text('name'),
    description: fields.optionalText('description') ?? '',
    blocks: fields.has('blocks')
        ? fields.objects('blocks').map(_blockFromFields).toList()
        : [PlanBlock(workouts: _workoutsFrom(fields))],
    assistantEnabled: fields.optionalFlag('assistant') ?? true,
    fixedTests: [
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
    schedule: switch (fields.optionalObject('schedule')) {
      final schedule? => scheduleFromFields(schedule),
      null => null,
    },
  );
}

PlanBlock _blockFromFields(JsonFields fields) => PlanBlock(
  name: fields.optionalText('name') ?? '',
  weeks: fields.number('weeks'),
  isDeload: fields.flag('deload'),
  workouts: _workoutsFrom(fields),
  tests: [
    for (final test in fields.objects('tests')) ?blockTestFromFields(test),
  ],
);

List<Workout> _workoutsFrom(JsonFields fields) =>
    fields.objects('workouts').map(workoutFromFields).toList();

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
  final sideSets = _sideSetsFrom(fields);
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
  final changes = fields.objects('changes').map(_changeFromFields).toList();
  final rampUp = switch (fields.optionalText('rampUp')) {
    final text? => RampUp.parse(text, barKg: fields.optionalDecimal('barKg')),
    null => null,
  };
  final tempo = switch (fields.optionalText('tempo')) {
    final text? => Tempo.parse(text),
    null => null,
  };

  switch (fields.text('type')) {
    case 'strength':
      return StrengthExercise(
        name: name,
        reps: IntRange.parse(fields.text('reps')),
        tempo: tempo,
        rampUp: rampUp,
        // Nieznany tryb z nowszej wersji aplikacji działa jak automatyczny.
        progression:
            ProgressionMode.values.asNameMap()[fields.optionalText(
              'progression',
            )] ??
            ProgressionMode.auto,
        pattern: patternFrom(fields),
        sets: sets,
        sideSets: sideSets,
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
        changes: changes,
      );
    case 'repTotal':
      return RepTotalExercise(
        name: name,
        total: fields.number('total'),
        tempo: tempo,
        rampUp: rampUp,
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
        changes: changes,
      );
    case 'timed':
      return TimedExercise(
        name: name,
        duration: Duration(seconds: fields.number('seconds')),
        sets: sets,
        sideSets: sideSets,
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
        changes: changes,
      );
    case 'distance':
      return DistanceExercise(
        name: name,
        lengths: IntRange.parse(fields.text('lengths')),
        lengthMeters: fields.number('lengthMeters'),
        movement: fields.optionalText('movement'),
        sets: sets,
        sideSets: sideSets,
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
        changes: changes,
      );
    case 'special':
      return SpecialExercise(
        name: name,
        technique: techniqueFrom(fields.object('technique')),
        rampUp: rampUp,
        sets: sets,
        sideSets: sideSets,
        rest: rest,
        sideRest: sideRest,
        perSide: perSide,
        startSide: startSide,
        tracksWeight: tracksWeight,
        usesBodyweight: usesBodyweight,
        weightStepKg: weightStepKg,
        reserveTargets: reserveTargets,
        isIsolation: isIsolation,
        group: group,
        notes: notes,
        changes: changes,
      );
    case 'endurance':
      return enduranceFromFields(
        fields,
        name: name,
        notes: notes,
        changes: changes,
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
