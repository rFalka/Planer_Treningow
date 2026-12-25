import '../domain/errors.dart';
import '../domain/int_range.dart';
import '../domain/language.dart';
import '../domain/set_pattern/set_pattern.dart';
import '../domain/technique/technique.dart';
import 'json_fields.dart';

/// Technika specjalistyczna w planie, w historii i w kodzie do wysłania.
Map<String, Object?> techniqueToJson(
  Technique technique,
) => switch (technique) {
  Cluster(:final reps, :final pause) => {
    'kind': 'cluster',
    'reps': reps,
    'pauseSeconds': pause.inSeconds,
  },
  RestPause(:final reps, :final miniSets, :final miniReps, :final pause) => {
    'kind': 'restPause',
    'reps': rangeToText(reps),
    'miniSets': miniSets,
    'miniReps': rangeToText(miniReps),
    'pauseSeconds': pause.inSeconds,
  },
  DropSet(:final reps, :final drops, :final reduction) => {
    'kind': 'dropSet',
    'reps': rangeToText(reps),
    'drops': drops,
    'reduction': reduction,
  },
  TimedReps(:final count, :final seconds, :final pause) => {
    'kind': 'timedReps',
    'count': count,
    'seconds': rangeToText(seconds),
    if (pause > Duration.zero) 'pauseSeconds': pause.inSeconds,
  },
  TimedAmrap(:final time) => {'kind': 'timedAmrap', 'seconds': time.inSeconds},
  Emom(:final reps, :final rounds, :final interval) => {
    'kind': 'emom',
    'reps': reps,
    'rounds': rounds,
    'intervalSeconds': interval.inSeconds,
  },
};

Technique techniqueFrom(JsonFields fields) {
  IntRange range(String name) => IntRange.parse(fields.text(name));
  final pause = Duration(seconds: fields.optionalNumber('pauseSeconds') ?? 0);
  return switch (fields.text('kind')) {
    'cluster' => Cluster(reps: fields.list<int>('reps'), pause: pause),
    'restPause' => RestPause(
      reps: range('reps'),
      miniSets: fields.number('miniSets'),
      miniReps: range('miniReps'),
      pause: pause,
    ),
    'dropSet' => DropSet(
      reps: range('reps'),
      drops: fields.number('drops'),
      reduction: fields.decimal('reduction'),
    ),
    'timedReps' => TimedReps(
      count: fields.number('count'),
      seconds: range('seconds'),
      pause: pause,
    ),
    'timedAmrap' => TimedAmrap(Duration(seconds: fields.number('seconds'))),
    'emom' => Emom(
      reps: fields.number('reps'),
      rounds: fields.number('rounds'),
      interval: Duration(seconds: fields.number('intervalSeconds')),
    ),
    final kind => throw StorageException(
      tr('Nieznana technika „$kind”.', 'Unknown technique “$kind”.'),
    ),
  };
}

/// Pole ćwiczenia albo zmiany tygodniowej z układem serii. Każdy układ ma
/// swoją nazwę pola, tak jak w planach sprzed piramidy.
Map<String, Object?> patternToJson(SetPattern? pattern) => switch (pattern) {
  null => const {},
  BackOff(:final topSets, :final reps, :final reduction) => {
    'backOff': {
      if (topSets > 1) 'topSets': topSets,
      'reps': rangeToText(reps),
      'reduction': reduction,
    },
  },
  Pyramid(:final before, :final topReserve, :final isTopAmrap, :final after) =>
    {
      'pyramid': {
        if (before.isNotEmpty) 'before': before.map(_patternSetToJson).toList(),
        'topReserve': ?topReserve,
        if (isTopAmrap) 'topAmrap': true,
        if (after.isNotEmpty) 'after': after.map(_patternSetToJson).toList(),
      },
    },
};

Map<String, Object?> _patternSetToJson(PatternSet set) => {
  'reps': rangeToText(set.reps),
  'share': set.share,
  'reserve': ?set.reserve,
  if (set.isAmrap) 'amrap': true,
};

SetPattern? patternFrom(JsonFields fields) {
  if (fields.optionalObject('backOff') case final backOff?) {
    return BackOff(
      topSets: backOff.optionalNumber('topSets') ?? 1,
      reps: IntRange.parse(backOff.text('reps')),
      reduction: backOff.decimal('reduction'),
    );
  }
  if (fields.optionalObject('pyramid') case final pyramid?) {
    return Pyramid(
      before: pyramid.objects('before').map(_patternSetFrom).toList(),
      topReserve: pyramid.optionalNumber('topReserve'),
      isTopAmrap: pyramid.flag('topAmrap'),
      after: pyramid.objects('after').map(_patternSetFrom).toList(),
    );
  }
  return null;
}

PatternSet _patternSetFrom(JsonFields fields) => PatternSet(
  reps: IntRange.parse(fields.text('reps')),
  share: fields.decimal('share'),
  reserve: fields.optionalNumber('reserve'),
  isAmrap: fields.flag('amrap'),
);

/// Zakres w zapisie, który czyta [IntRange.parse], np. „8-10”.
String rangeToText(IntRange range) =>
    range.min == range.max ? '${range.min}' : '${range.min}-${range.max}';
