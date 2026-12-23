import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/endurance_progress.dart';
import 'package:planer_treningow/domain/endurance_result.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/heart_rate_analysis.dart';
import 'package:planer_treningow/domain/heart_rate_track.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/plan_block.dart';
import 'package:planer_treningow/domain/plan_schedule.dart';
import 'package:planer_treningow/domain/recording/channel.dart';
import 'package:planer_treningow/domain/recording/recording.dart';
import 'package:planer_treningow/domain/set_result.dart';
import 'package:planer_treningow/domain/training_plan.dart';
import 'package:planer_treningow/domain/training_week.dart';
import 'package:planer_treningow/domain/watch_workout.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/domain/workout_variant.dart';

import '../endurance.dart';
import '../recordings.dart';

final _throwsInvalid = throwsA(isA<ValidationException>());
final _start = DateTime(2026, 12, 21, 17);
final _now = DateTime(2026, 12, 21, 20);

/// 5 min rozgrzewki, 4 × 3 min co 2 min i 5 min rozchodzenia: 28 min.
final _intervals = endurance(
  '4 × 3 min, przerwa 2 min',
  warmUp: '5 min Z2',
  coolDown: '5 min Z1',
);

const _warmUp = (300, 0.4);
const _coolDown = (300, 0.2);
final _main = intervalsOf(4, 180, rest: 120);

final _squat = StrengthExercise(
  name: 'Squat',
  reps: IntRange.exactly(5),
  tracksWeight: true,
);

Workout _workout([List<Exercise>? exercises]) =>
    Workout(name: 'Schody', mainExercises: exercises ?? [_intervals]);

TrainingPlan _plan([Workout? workout]) =>
    TrainingPlan(id: 'plan', name: 'Plan', workouts: [workout ?? _workout()]);

Recording _recording(List<Effort> efforts, {DateTime? start}) => recordingOf(
  efforts,
  channels: const {Channel.heartRate, Channel.speed},
  start: start ?? _start,
);

WatchWorkout _watch(
  List<Effort> efforts, {
  Workout? workout,
  TrainingPlan? plan,
  DateTime? start,
}) {
  final planned = workout ?? _workout();
  return WatchWorkout.of(
    _recording(efforts, start: start),
    plan: plan ?? _plan(planned),
    workout: planned,
  );
}

EnduranceResult _resultOf(WatchRun run) =>
    EnduranceResult(startedAt: run.run.startedAt, laps: run.run.laps);

/// Odcinki jako (numer, początek, długość) w sekundach od startu zapisu.
List<(int, int, int)> _lapsIn(WatchRun run) {
  final offset = run.run.startedAt.difference(_start).inSeconds;
  return [
    for (final (:step, :start, :duration) in run.run.laps)
      (step, offset + start.inSeconds, duration.inSeconds),
  ];
}

/// Porównuje odcinki z dokładnością do kilku sekund, bo granice szuka się na
/// wykresie.
void _expectLaps(WatchRun run, List<(int, int, int)> expected) {
  final laps = _lapsIn(run);
  expect(laps.map((lap) => lap.$1), expected.map((lap) => lap.$1));
  for (final (index, lap) in laps.indexed) {
    expect(lap.$2, closeTo(expected[index].$2, 5), reason: 'początek $index');
    expect(lap.$3, closeTo(expected[index].$3, 10), reason: 'długość $index');
  }
}

void main() {
  group('Protokół w zapisie', () {
    test('cały plan, choć zegarek włączono minutę wcześniej', () {
      final run = _watch([(60, 0.1), _warmUp, ..._main, _coolDown])
          .find(_intervals);
      _expectLaps(run, [
        (0, 60, 300),
        (1, 360, 180),
        (2, 540, 120),
        (3, 660, 180),
        (4, 840, 120),
        (5, 960, 180),
        (6, 1140, 120),
        (7, 1260, 180),
        (8, 1440, 300),
      ]);
      expect(run.isClear, isTrue);
      expect(run.coverage, (done: 9, planned: 9));
      expect(run.firstWorkAt.inSeconds, closeTo(360, 5));
    });

    test('zegarek włączony dopiero w trakcie rozgrzewki', () {
      final run = _watch([(120, 0.4), ..._main, _coolDown]).find(_intervals);
      _expectLaps(run, [
        (0, 0, 120),
        (1, 120, 180),
        (2, 300, 120),
        (3, 420, 180),
        (4, 600, 120),
        (5, 720, 180),
        (6, 900, 120),
        (7, 1020, 180),
        (8, 1200, 300),
      ]);
    });

    test('zegarek zatrzymany w trakcie rozchodzenia', () {
      final run = _watch([_warmUp, ..._main, (90, 0.2)]).find(_intervals);
      expect(_lapsIn(run), hasLength(9));
      expect(_lapsIn(run).last.$1, 8);
      expect(_lapsIn(run).last.$3, closeTo(90, 10));
    });

    test('trening przerwany w trzecim interwale', () {
      final run = _watch([
        _warmUp,
        ...intervalsOf(2, 180, rest: 120),
        (120, 0.35),
        (60, 0.95),
      ]).find(_intervals);
      // Przerwany interwał liczy się tyle, ile trwał, jak w aplikacji.
      _expectLaps(run, [
        (0, 0, 300),
        (1, 300, 180),
        (2, 480, 120),
        (3, 600, 180),
        (4, 780, 120),
        (5, 900, 60),
      ]);
      expect(run.coverage, (done: 6, planned: 9));
    });

    test('ciągły wysiłek nie ma przerw, więc nie ma czego podejrzewać', () {
      final steady = endurance('30 min Z2', warmUp: '', coolDown: '');
      final run = _watch([
        (1800, 0.5),
      ], workout: _workout([steady])).find(steady);
      expect(_lapsIn(run), [(0, 0, 1800)]);
      expect(run.isClear, isTrue);
    });

    test('zegarek włączony dopiero w pierwszym interwale', () {
      final run = _watch([(100, 0.95), ..._main.skip(1), _coolDown])
          .find(_intervals);
      _expectLaps(run, [
        (1, 0, 100),
        (2, 100, 120),
        (3, 220, 180),
        (4, 400, 120),
        (5, 520, 180),
        (6, 700, 120),
        (7, 820, 180),
        (8, 1000, 300),
      ]);
    });

    test('dystans zamiast czasu', () {
      final track = endurance(
        '3 × 800 m, przerwa 2 min',
        warmUp: '5 min Z2',
        coolDown: '',
      );
      final run = _watch([
        _warmUp,
        ...intervalsOf(3, 187, rest: 120),
      ], workout: _workout([track])).find(track);
      final laps = _lapsIn(run);
      expect(laps.map((lap) => lap.$1), [0, 1, 2, 3, 4, 5]);
      // 800 m w tempie ok. 4,3 m/s.
      expect(laps[1].$2, closeTo(300, 10));
      expect(laps[1].$3, closeTo(187, 15));
    });

    test('plik z innego treningu słabo pasuje', () {
      final run = _watch([(1800, 0.5)]).find(_intervals);
      expect(run.isClear, isFalse);
    });

    test('zapis krótszy niż pierwszy interwał nie pasuje do niczego', () {
      expect(() => _watch([(100, 0.5)]).find(_intervals), _throwsInvalid);
    });

    test('przesunięcie nie wychodzi poza zapis', () {
      final run = _watch([(30, 0.1), _warmUp, ..._main, _coolDown])
          .find(_intervals);
      const step = Duration(seconds: 5);
      final later = run.shiftedBy(-step);
      expect(later.firstWorkAt, run.firstWorkAt - step);
      expect(later.run.startedAt.difference(run.run.startedAt), -step);
      expect(later.run.laps, run.run.laps);
      expect(run.shiftedBy(const Duration(minutes: -5)), same(run));
      expect(run.shiftedBy(const Duration(minutes: 5)), same(run));
    });
  });

  group('Trening do historii', () {
    final efforts = [_warmUp, ..._main, _coolDown];

    test('wygląda jak zrobiony z aplikacją', () {
      final watch = _watch(efforts);
      final run = watch.find(watch.protocols.single);
      final completed = watch.completed(
        _intervals,
        _resultOf(run),
        addedAt: _now,
      );
      expect(completed.workoutName, 'Schody');
      expect(completed.startedAt, _start);
      expect(completed.duration, const Duration(minutes: 28));
      expect(completed.origin!.planId, 'plan');
      expect(completed.origin!.workoutName, 'Schody');
      expect(completed.variant, isNull);
      expect(completed.heartRate!.addedAt, _now);

      final entry = EnduranceHistory([completed]).entries.single;
      final analysis = HeartRateAnalysis.of(entry)!;
      expect(analysis.intervals, hasLength(4));
    });

    test('dopisuje się do siłowni z tego samego dnia', () {
      final workout = _workout([_squat, _intervals]);
      final plan = _plan(workout);
      final strength = CompletedWorkout(
        workoutName: 'Schody',
        startedAt: DateTime(2026, 12, 21, 16),
        finishedAt: DateTime(2026, 12, 21, 16, 50),
        origin: plan.originOf('Schody', now: _start),
        comment: 'Lekko',
        logs: [
          ExerciseLog(
            exerciseName: 'Squat',
            exercise: _squat,
            results: [
              SetResult(measure: Measure.reps, value: 5, weightKg: 100),
            ],
          ),
        ],
      );
      final watch = _watch(efforts, workout: workout, plan: plan);
      final result = _resultOf(watch.find(_intervals));
      final completed = watch.completed(
        _intervals,
        result,
        addedAt: _now,
        history: [strength],
      );
      expect(completed.startedAt, strength.startedAt);
      expect(completed.finishedAt, result.endedAt);
      expect(completed.comment, 'Lekko');
      expect(completed.logs.map((log) => log.exerciseName), [
        'Squat',
        'VO2max',
      ]);
      expect(completed.heartRate, isNotNull);

      // Drugi raz tego samego pliku się nie doda.
      expect(
        () => watch.completed(
          _intervals,
          result,
          addedAt: _now,
          history: [completed],
        ),
        _throwsInvalid,
      );
    });

    test('wczorajszy wpis zostaje osobno', () {
      final yesterday = _watch(
        efforts,
        start: _start.subtract(const Duration(days: 1)),
      );
      final first = yesterday.completed(
        _intervals,
        _resultOf(yesterday.find(_intervals)),
        addedAt: _now,
      );
      final watch = _watch(efforts);
      final completed = watch.completed(
        _intervals,
        _resultOf(watch.find(_intervals)),
        addedAt: _now,
        history: [first],
      );
      expect(completed.startedAt, _start);
      expect(completed.logs, hasLength(1));
    });

    test('bierze protokół i numer z tygodnia, w którym był', () {
      final growing = endurance(
        '4 × 3 min, przerwa 2 min',
        warmUp: '5 min Z2',
        coolDown: '5 min Z1',
        weeks: const {2: '5 × 3 min, przerwa 2 min'},
      );
      final plan = TrainingPlan(
        id: 'plan',
        name: 'Plan',
        schedule: PlanSchedule(start: TrainingWeek.of(DateTime(2026, 12, 7))),
        blocks: [
          PlanBlock(
            weeks: 4,
            workouts: [
              _workout([growing]),
            ],
          ),
        ],
      );
      WatchWorkout on(DateTime day) => _watch(
        efforts,
        plan: plan,
        workout: plan.workoutsAt(_start).single,
        start: day,
      );
      final first = on(DateTime(2026, 12, 8, 17));
      final second = on(DateTime(2026, 12, 15, 17));
      expect(first.protocols.single.goal, contains('4 × 3 min'));
      expect(second.protocols.single.goal, contains('5 × 3 min'));
    });

    test('deload z planu zostaje deloadem', () {
      final plan = TrainingPlan(
        id: 'plan',
        name: 'Plan',
        schedule: PlanSchedule(start: TrainingWeek.of(_start)),
        blocks: [
          PlanBlock(weeks: 1, isDeload: true, workouts: [_workout()]),
        ],
      );
      final watch = _watch(efforts, plan: plan);
      final completed = watch.completed(
        _intervals,
        _resultOf(watch.find(_intervals)),
        addedAt: _now,
      );
      expect(completed.variant, WorkoutVariant.deload);
      expect(completed.workoutName, 'Schody · deload');
      expect(completed.origin!.workoutName, 'Schody');
      expect(completed.origin!.week, 1);
    });

    test('bez daty w pliku nie wiadomo, kiedy był', () {
      expect(
        () => _watch(efforts, start: DateTime.utc(1989, 12, 31)),
        _throwsInvalid,
      );
    });

    test('trening bez protokołu nie ma czego brać z zegarka', () {
      expect(WatchWorkout.isPossibleFor(_workout([_squat])), isFalse);
      expect(WatchWorkout.isPossibleFor(_workout()), isTrue);
    });
  });

  group('Tętno z dwóch plików', () {
    HeartRateTrack track(int from, List<int> beats, {int added = 0}) =>
        HeartRateTrack(
          start: _start.add(Duration(seconds: from)),
          beats: beats,
          addedAt: _now.add(Duration(minutes: added)),
        );

    test('łączy się w jeden zapis z luką pomiędzy', () {
      final joined = track(0, [100, 101]).joined(track(4, [120], added: 1));
      expect(joined.start, _start);
      expect(joined.beats, [100, 101, 0, 0, 120]);
      expect(joined.addedAt, _now.add(const Duration(minutes: 1)));
    });

    test('w tym samym czasie wygrywa nowszy, a luki wypełnia starszy', () {
      final older = track(0, [100, 101, 102]);
      final newer = track(1, [150, 0], added: 1);
      expect(older.joined(newer).beats, [100, 150, 102]);
      expect(newer.joined(older).beats, [100, 150, 102]);
    });
  });
}
