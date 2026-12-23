import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/data/history_repository.dart';
import 'package:planer_treningow/data/json_fields.dart';
import 'package:planer_treningow/data/plan_json.dart';
import 'package:planer_treningow/data/plan_share.dart';
import 'package:planer_treningow/data/results_share.dart';
import 'package:planer_treningow/data/session_json.dart';
import 'package:planer_treningow/domain/assistant_signals.dart';
import 'package:planer_treningow/domain/client.dart';
import 'package:planer_treningow/domain/comeback.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/exercise_library.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/lighter_week.dart';
import 'package:planer_treningow/domain/progress.dart';
import 'package:planer_treningow/domain/progression.dart';
import 'package:planer_treningow/domain/ramp_up.dart';
import 'package:planer_treningow/domain/set_result.dart';
import 'package:planer_treningow/domain/side_sets.dart';
import 'package:planer_treningow/domain/split_set_result.dart';
import 'package:planer_treningow/domain/strength_model.dart';
import 'package:planer_treningow/domain/strength_test.dart';
import 'package:planer_treningow/domain/taper.dart';
import 'package:planer_treningow/domain/technique/technique.dart';
import 'package:planer_treningow/domain/test_prediction.dart';
import 'package:planer_treningow/domain/training_plan.dart';
import 'package:planer_treningow/domain/week_change.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/domain/workout_session.dart';
import 'package:planer_treningow/domain/workout_variant.dart';

final _today = DateTime(2026, 12, 23, 18);
final _throwsInvalid = throwsA(isA<ValidationException>());

const _halfMinute = Duration(seconds: 30);

final _cluster = Cluster(reps: const [2, 2, 2], pause: _halfMinute);
final _amrap = TimedAmrap(const Duration(minutes: 1));
final _emom = Emom(reps: 3, rounds: 10);
final _dropSet = DropSet(reps: IntRange(8, 10), drops: 2, reduction: 0.2);
final _timedReps = TimedReps(count: 3, seconds: IntRange(4, 6));
final _restPause = RestPause(
  reps: IntRange(12, 15),
  miniSets: 4,
  miniReps: IntRange(3, 5),
  pause: const Duration(seconds: 15),
);
final _techniques = <Technique>[
  _cluster,
  _restPause,
  _dropSet,
  _timedReps,
  _amrap,
  _emom,
];

SpecialExercise _exercise(
  Technique technique, {
  String name = 'Bench Press',
  int sets = 3,
  SideSets? sideSets,
  bool perSide = false,
  bool tracksWeight = true,
  bool usesBodyweight = false,
  List<int> reserve = const [],
  RampUp? rampUp,
  String? group,
  List<WeekChange> changes = const [],
}) => SpecialExercise(
  name: name,
  technique: technique,
  sets: sets,
  sideSets: sideSets,
  perSide: perSide,
  tracksWeight: tracksWeight,
  usesBodyweight: usesBodyweight,
  reserveTargets: reserve,
  rampUp: rampUp,
  group: group,
  changes: changes,
);

SplitSetResult _parts(List<int> values, {double? kg = 100, int? rir}) =>
    SplitSetResult.even(
      measure: Measure.reps,
      values: values,
      weightKg: kg,
      reserve: rir,
    );

/// Trening [daysAgo] dni temu z wynikami [results].
CompletedWorkout _done(
  int daysAgo,
  Exercise planned,
  List<SetResult> results, {
  WorkoutVariant? variant,
}) {
  final day = _today.subtract(Duration(days: daysAgo));
  return CompletedWorkout(
    workoutName: 'A',
    startedAt: day,
    finishedAt: day.add(const Duration(hours: 1)),
    variant: variant,
    logs: [
      ExerciseLog(
        exerciseName: planned.name,
        exercise: planned,
        results: results,
      ),
    ],
  );
}

PreviousPerformance? _previous(
  Exercise exercise,
  List<CompletedWorkout> workouts, {
  WorkoutVariant? variant,
}) => const ProgressionAdvisor(ClassicModel()).previousFor(
  TrainingHistory(workouts),
  exercise,
  today: _today,
  variant: variant,
);

Exercise _read(Map<String, Object?> json) =>
    exerciseFromFields(JsonFields.of(json));

void main() {
  group('Zapis w planie', () {
    test('serie stoją przed techniką', () {
      expect(_exercise(_cluster).prescription, '3 × (2 + 2 + 2) powt.');
      expect(_exercise(_timedReps).prescription, '3 × (3 × 4–6 s)');
      expect(
        _exercise(
          _cluster,
          perSide: true,
          sideSets: SideSets(left: 2, right: 3),
        ).prescription,
        'P: 3, L: 2 × (2 + 2 + 2) powt.',
      );
    });

    test('jedna seria EMOM albo AMRAP-u nie ma „1 ×”', () {
      expect(_exercise(_emom, sets: 1).prescription, '10 × 3 powt. co 1 min');
      expect(_exercise(_amrap, sets: 1).prescription, 'maks. powt. w 1 min');
      expect(_exercise(_amrap).prescription, '3 × maks. powt. w 1 min');
      expect(_exercise(_cluster, sets: 1).prescription, startsWith('1 × '));
      expect(
        _exercise(_amrap, sets: 1, perSide: true).prescription,
        contains('na stronę'),
      );
    });

    test('nagłówek treningu zna technikę i jej zasady', () {
      final exercise = _exercise(_cluster);
      expect(exercise.techniqueName, 'Klaster');
      expect(exercise.manner, '30 s między mini-seriami');
      expect(exercise.explanations.single.text, _cluster.rules);
      expect(exercise.suggestedValue, 6);
    });

    test('czas odlicza tylko technika, którą kończy zegar', () {
      expect(_exercise(_amrap).countdown, const Duration(minutes: 1));
      expect(_exercise(_cluster).countdown, isNull);
      expect(_exercise(_timedReps).measure, Measure.seconds);
    });

    test('odrzuca ustawienia bez sensu', () {
      expect(() => _exercise(_amrap, reserve: const [2]), _throwsInvalid);
      expect(() => _exercise(_emom, group: 'A'), _throwsInvalid);
      expect(
        () => _exercise(
          _cluster,
          tracksWeight: false,
          rampUp: RampUp.parse('5 x 50%'),
        ),
        _throwsInvalid,
      );
      expect(_exercise(_cluster, group: 'A').group, 'A');
      expect(_exercise(_cluster).withGroup('A').group, 'A');
    });

    test('kopia zachowuje wszystko, czego nie zmienia', () {
      final exercise = _exercise(
        _cluster,
        reserve: const [3, 2, 2],
        rampUp: RampUp.parse('5 x 50%'),
        changes: [
          WeekChange(fromWeek: 2, sets: 4, reserveTargets: const [2]),
        ],
      );
      final copy = exercise.copyWith();
      expect(exerciseToJson(copy), exerciseToJson(exercise));
    });
  });

  group('Wynik serii', () {
    test('musi mieć części, jeśli technika je ma', () {
      final plain = SetResult(measure: Measure.reps, value: 6, weightKg: 100);
      expect(() => _exercise(_cluster).checkResult(plain), _throwsInvalid);
      _exercise(_cluster).checkResult(_parts([2, 2, 2]));
      _exercise(_amrap).checkResult(plain);
    });

    test('ciężaru bez pola ciężaru nie da się zapisać', () {
      expect(
        () => _exercise(
          _cluster,
          tracksWeight: false,
        ).checkResult(_parts([2, 2, 2])),
        _throwsInvalid,
      );
    });

    test('trening prowadzi przez klastry jak przez zwykłe serie', () {
      final session = WorkoutSession(
        startedAt: _today,
        workout: Workout(
          name: 'A',
          mainExercises: [_exercise(_cluster, sets: 2)],
        ),
      );
      session.logSet(0, _parts([2, 2, 2], rir: 2));
      expect(session.isStepComplete(0), isFalse);
      session.logSet(0, _parts([2, 2, 1], rir: 0));
      expect(session.isStepComplete(0), isTrue);

      final restored = sessionFromJson(
        sessionToJson((session: session, stepIndex: 0, savedAt: _today)),
      ).session;
      final result = restored.resultsFor(0).last as SplitSetResult;
      expect(result.parts.map((part) => part.value), [2, 2, 1]);
      expect(result.reserve, 0);
    });
  });

  group('Zmiana w kolejnym tygodniu', () {
    final harder = Cluster(reps: const [3, 3, 3], pause: _halfMinute);
    final exercise = _exercise(
      _cluster,
      changes: [
        WeekChange(fromWeek: 2, sets: 4),
        WeekChange(fromWeek: 3, technique: harder),
      ],
    );

    test('podnosi serie albo liczby techniki', () {
      expect(exercise.inWeek(1).prescription, '3 × (2 + 2 + 2) powt.');
      expect(exercise.inWeek(2).prescription, '4 × (2 + 2 + 2) powt.');
      expect(exercise.inWeek(3).prescription, '4 × (3 + 3 + 3) powt.');
    });

    test('opisuje technikę razem z krótką przerwą', () {
      expect(
        exercise.changes.last.describe(),
        '(3 + 3 + 3) powt., 30 s między mini-seriami',
      );
      expect(exercise.changes.last.isEmpty, isFalse);
      expect(exercise.changes.last.startingAt(5).technique, harder);
      expect(exercise.changes.last.withoutSides().technique, harder);
      expect(exercise.changes.last.withoutAmount(), isNull);
    });

    test('nie zmienia techniki na inną ani zwykłego ćwiczenia w technikę', () {
      expect(
        () => _exercise(
          _cluster,
          changes: [WeekChange(fromWeek: 2, technique: _dropSet)],
        ),
        _throwsInvalid,
      );
      expect(
        () => _exercise(
          _cluster,
          changes: [WeekChange(fromWeek: 2, range: IntRange(5, 6))],
        ),
        _throwsInvalid,
      );
      expect(
        () => StrengthExercise(
          name: 'Squat',
          reps: IntRange.exactly(5),
          changes: [WeekChange(fromWeek: 2, technique: _cluster)],
        ),
        _throwsInvalid,
      );
    });
  });

  group('Lżejszy tydzień i taper', () {
    test('ujmują serie, a ciężar i RIR zostają', () {
      final lighter = LighterWeek.lighten(
        _exercise(_cluster, sets: 4, reserve: const [2]),
      );
      expect(lighter.prescription, '2 × (2 + 2 + 2) powt.');
      expect(lighter.reserveTargets, [2]);
      expect(Taper.taper(_exercise(_cluster, sets: 4)).sets, 2);
    });

    test('w ćwiczeniu z jedną serią skracają samą technikę', () {
      expect(
        LighterWeek.lighten(_exercise(_emom, sets: 1)).prescription,
        '5 × 3 powt. co 1 min',
      );
      expect(
        Taper.taper(_exercise(_amrap, sets: 1)).prescription,
        'maks. powt. w 30 s',
      );
    });

    test('po przerwie odpada około jednej trzeciej serii', () {
      expect(Comeback.trimExercise(_exercise(_cluster)).sets, 2);
    });
  });

  group('Postępy', () {
    test('klaster nie wchodzi do szacunku 1RM ani do sygnałów', () {
      final done = _done(1, _exercise(_cluster), [
        _parts([2, 2, 2]),
      ]);
      final summary = TrainingHistory([done]).exerciseNamed('Bench Press')!;
      final entry = summary.entries.single;
      expect(entry.countsForOneRepMax, isFalse);
      expect(entry.estimatedOneRepMaxKg, isNull);
      expect(StrengthSample.of(entry), isNull);
      expect(entry.heaviestKg, 100);
      expect(summary.hasWeights, isTrue);
    });

    test('najlepsza seria porównuje się tylko z tą samą techniką', () {
      final minute = _exercise(_amrap, sets: 2, tracksWeight: false);
      final shorter = _exercise(
        TimedAmrap(_halfMinute),
        sets: 1,
        tracksWeight: false,
      );
      SetResult reps(int value) =>
          SetResult(measure: Measure.reps, value: value);
      final summary = TrainingHistory([
        _done(21, minute, [reps(30), reps(24)]),
        _done(14, shorter, [reps(50)]),
        _done(7, minute, [reps(28), reps(33)]),
      ]).exerciseNamed('Bench Press')!;
      final progress = summary.technique!;
      expect(progress.exercise.technique, _amrap);
      expect(progress.sets.map((set) => set.best.value), [30, 33]);
      expect(progress.sets.first.date.isBefore(progress.sets.last.date), true);
    });

    test('zwykłe ćwiczenie nie ma wykresu techniki', () {
      final plain = StrengthExercise(
        name: 'Squat',
        reps: IntRange.exactly(5),
        tracksWeight: true,
      );
      final summary = TrainingHistory([
        _done(1, plain, [
          SetResult(measure: Measure.reps, value: 5, weightKg: 100),
        ]),
      ]).exerciseNamed('Squat')!;
      expect(summary.technique, isNull);
    });

    test('lżejszy tydzień nie psuje wykresu techniki', () {
      final summary = TrainingHistory([
        _done(8, _exercise(_cluster), [
          _parts([2, 2, 2]),
        ]),
        _done(1, _exercise(_cluster), [
          _parts([1, 1]),
        ], variant: WorkoutVariant.lighter),
      ]).exerciseNamed('Bench Press')!;
      expect(summary.technique!.sets.map((set) => set.best.value), [6]);

      final onlyLighter = TrainingHistory([
        _done(1, _exercise(_cluster), [
          _parts([1, 1]),
        ], variant: WorkoutVariant.lighter),
      ]).exerciseNamed('Bench Press')!;
      expect(onlyLighter.technique, isNull);
    });

    test('sygnał o spadku formy pomija ćwiczenia z techniką', () {
      final cluster = _exercise(_cluster);
      final history = [
        for (final (index, kg) in [100.0, 80.0, 60.0, 40.0].indexed)
          _done(28 - 7 * index, cluster, [
            for (var set = 0; set < 3; set++) _parts([2, 2, 2], kg: kg, rir: 2),
          ]),
      ];
      final signals = const SignalFinder().after(
        history.last,
        TrainingHistory(history),
      );
      expect(signals, isEmpty);
    });
  });

  group('Ciężar na następny raz', () {
    final exercise = _exercise(_cluster, reserve: const [2]);

    test('rośnie, gdy wszystkie klastry wyszły w całości', () {
      final previous = _previous(exercise, [
        _done(7, exercise, [
          for (var set = 0; set < 3; set++) _parts([2, 2, 2], rir: 2),
        ]),
      ])!;
      expect(previous.isComparable, isTrue);
      expect(previous.advice!.kind, AdviceKind.increase);
      expect(
        previous.advice!.note,
        '+2,5 kg: poprzednio wszystkie serie zrobione w całości',
      );
    });

    test('zostaje, gdy w jednym zabrakło powtórzenia, serii albo RIR', () {
      for (final sets in [
        [
          _parts([2, 2, 2], rir: 2),
          _parts([2, 2, 2], rir: 2),
        ],
        [
          _parts([2, 2, 2], rir: 2),
          _parts([2, 2, 2], rir: 2),
          _parts([2, 2, 1], rir: 2),
        ],
        [
          _parts([2, 2, 2], rir: 2),
          _parts([2, 2, 2], rir: 2),
          _parts([2, 2, 2], rir: 1),
        ],
      ]) {
        final previous = _previous(exercise, [_done(7, exercise, sets)])!;
        expect(previous.advice, isNull);
        expect(previous.weightIncreaseKg, isNull);
      }
    });

    test('nie wynika z innej techniki ani ze zwykłych serii', () {
      final other = _exercise(
        Cluster(reps: const [2, 2, 2], pause: const Duration(seconds: 20)),
        reserve: const [2],
      );
      final previous = _previous(exercise, [
        _done(7, other, [
          for (var set = 0; set < 3; set++) _parts([2, 2, 2], rir: 2),
        ]),
      ])!;
      expect(previous.isComparable, isFalse);
      expect(previous.advice, isNull);
    });

    test('AMRAP na czas nie dostaje cięższego ciężaru', () {
      final amrap = _exercise(_amrap, sets: 1);
      final previous = _previous(amrap, [
        _done(7, amrap, [
          SetResult(measure: Measure.reps, value: 60, weightKg: 20),
        ]),
      ])!;
      expect(previous.isComparable, isTrue);
      expect(previous.advice, isNull);
      expect(previous.weightIncreaseKg, isNull);
    });

    test('po przerwie jest niższy, a w lżejszym tygodniu ten sam', () {
      List<SetResult> full() => [
        for (var set = 0; set < 3; set++) _parts([2, 2, 2], rir: 2),
      ];
      final comeback = _previous(exercise, [_done(35, exercise, full())])!;
      expect(comeback.advice!.isAfterBreak, isTrue);
      expect(comeback.advice!.weightAfter(100), lessThan(100));

      final lighter = _previous(LighterWeek.lighten(exercise), [
        _done(7, exercise, full()),
      ], variant: WorkoutVariant.lighter)!;
      expect(
        lighter.advice!.note,
        'Lżejszy tydzień: 100 kg jak ostatnio, RIR 2',
      );
    });
  });

  group('Zapis do pliku i kodu', () {
    test('każda technika wraca taka sama', () {
      for (final technique in _techniques) {
        final exercise = _exercise(technique, sets: 2);
        final copy = _read(exerciseToJson(exercise));
        expect(copy, isA<SpecialExercise>());
        expect((copy as SpecialExercise).technique, technique);
        expect(exerciseToJson(copy), exerciseToJson(exercise));
      }
    });

    test('wraca też rozgrzewka, strony, RIR i zmiany tygodniowe', () {
      final exercise = _exercise(
        _cluster,
        perSide: true,
        sideSets: SideSets(left: 2, right: 3),
        reserve: const [3, 2, 2],
        rampUp: RampUp.parse('5 x bar, 3 x 60%', barKg: 15),
        changes: [
          WeekChange(
            fromWeek: 2,
            technique: Cluster(reps: const [3, 3, 3], pause: _halfMinute),
          ),
        ],
      );
      final copy = _read(exerciseToJson(exercise)) as SpecialExercise;
      expect(copy.sideSets, exercise.sideSets);
      expect(copy.reserveTargets, exercise.reserveTargets);
      expect(copy.rampUp!.barKg, 15);
      expect(copy.inWeek(2).prescription, exercise.inWeek(2).prescription);
    });

    test('nieznana technika to błąd pliku, a nie awaria', () {
      final json = exerciseToJson(_exercise(_cluster));
      json['technique'] = {'kind': 'piramida'};
      expect(() => _read(json), throwsA(isA<StorageException>()));
      json['technique'] = {'kind': 'cluster', 'reps': <int>[]};
      expect(() => _read(json), throwsA(isA<AppException>()));
      json.remove('technique');
      expect(() => _read(json), throwsA(isA<AppException>()));
    });

    test('drop set zapisuje ciężar każdej części, a klaster jeden', () {
      final drops = SplitSetResult(
        measure: Measure.reps,
        reserve: 1,
        parts: const [
          (value: 10, weightKg: 40),
          (value: 8, weightKg: 32.5),
          (value: 7, weightKg: 25),
        ],
      );
      final json = setResultToJson(drops);
      expect(json['partWeights'], [40, 32.5, 25]);
      final copy = setResultFrom(JsonFields.of(json)) as SplitSetResult;
      expect(copy.parts, drops.parts);
      expect(copy.reserve, 1);

      final cluster = setResultToJson(_parts([2, 2, 1]));
      expect(cluster['parts'], [2, 2, 1]);
      expect(cluster.containsKey('partWeights'), isFalse);
      final back = setResultFrom(JsonFields.of(cluster)) as SplitSetResult;
      expect(back.parts.map((part) => part.weightKg), [100, 100, 100]);
    });

    test('wyniki dla trenera wracają z częściami serii', () {
      final results = [
        _parts([2, 2, 1], rir: 1),
        _parts([2, 2, 2], rir: 2),
      ];
      final code = const ResultsCode().encode(
        ClientReport(
          senderId: 'telefon',
          name: 'Anna',
          sentAt: _today,
          workouts: [_done(1, _exercise(_cluster), results)],
        ),
      );
      expect(code, startsWith('WYNIKI3.'));
      final log = const ResultsCode().decode(code).workouts.single.logs.single;
      expect((log.exercise! as SpecialExercise).technique, _cluster);
      expect(
        log.results.map((result) => result.summary),
        results.map((result) => result.summary),
      );
    });

    test('starsza aplikacja widzi, że plan jest z nowszej wersji', () {
      TrainingPlan planWith(Exercise exercise) => TrainingPlan(
        id: 'plan',
        name: 'Plan',
        workouts: [
          Workout(name: 'A', mainExercises: [exercise]),
        ],
      );
      expect(codeVersionOf(planWith(_exercise(_cluster))), 3);
      expect(
        encodePlanCode(planWith(_exercise(_cluster)), sharedAt: _today),
        contains('PLANER3'),
      );
      expect(
        codeVersionOf(
          planWith(StrengthExercise(name: 'Squat', reps: IntRange(5, 5))),
        ),
        1,
      );
    });
  });

  group('Test siły', () {
    TrainingPlan planWith(List<Exercise> exercises) => TrainingPlan(
      id: 'plan',
      name: 'Plan',
      workouts: [Workout(name: 'A', mainExercises: exercises)],
    );
    final plain = StrengthExercise(
      name: 'Bench Press',
      reps: IntRange(5, 5),
      tracksWeight: true,
    );

    test('może być z ćwiczenia, które plan ma tylko w klastrach', () {
      final cluster = _exercise(_cluster);
      expect(planWith([cluster]).testableNamed('bench press'), cluster);
      expect(planWith([cluster, plain]).testableNamed('bench press'), plain);
      expect(
        planWith([_exercise(_timedReps)]).testableNamed('Bench Press'),
        isNull,
      );

      final attempts = TestExercises.build(
        TestedExercise(name: 'Bench Press', kind: TestKind.oneRepMax),
        cluster,
      );
      expect(attempts.sets, 3);
      expect(attempts.prescription, '3 × 1 powt.');
    });
  });

  test('podpowiedź nazwy woli ćwiczenie tą samą techniką', () {
    final plain = StrengthExercise(name: 'Squat', reps: IntRange(5, 5));
    final plans = [
      TrainingPlan(
        id: 'plan',
        name: 'Plan',
        workouts: [
          Workout(
            name: 'A',
            mainExercises: [
              plain,
              _exercise(_cluster, name: 'Squat'),
            ],
          ),
        ],
      ),
    ];
    Exercise find({bool Function(Exercise)? prefers}) => ExerciseLibrary(
      plans,
      WorkoutPhase.main,
      prefers: prefers,
    ).search('squat').single;
    expect(find(), isA<StrengthExercise>());
    expect(
      find(prefers: (exercise) => exercise is SpecialExercise),
      isA<SpecialExercise>(),
    );
  });
}
