import '../domain/back_off.dart';
import '../domain/errors.dart';
import '../domain/int_range.dart';
import '../domain/language.dart';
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

Map<String, Object?> backOffToJson(BackOff backOff) => {
  if (backOff.topSets > 1) 'topSets': backOff.topSets,
  'reps': rangeToText(backOff.reps),
  'reduction': backOff.reduction,
};

BackOff backOffFrom(JsonFields fields) => BackOff(
  topSets: fields.optionalNumber('topSets') ?? 1,
  reps: IntRange.parse(fields.text('reps')),
  reduction: fields.decimal('reduction'),
);

/// Zakres w zapisie, który czyta [IntRange.parse], np. „8-10”.
String rangeToText(IntRange range) =>
    range.min == range.max ? '${range.min}' : '${range.min}-${range.max}';
