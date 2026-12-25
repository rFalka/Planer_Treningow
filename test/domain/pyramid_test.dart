import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/data/json_fields.dart';
import 'package:planer_treningow/data/plan_json.dart';
import 'package:planer_treningow/domain/assistant_signals.dart';
import 'package:planer_treningow/domain/comeback.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/lighter_week.dart';
import 'package:planer_treningow/domain/progress.dart';
import 'package:planer_treningow/domain/progression.dart';
import 'package:planer_treningow/domain/ramp_up.dart';
import 'package:planer_treningow/domain/set_correction.dart';
import 'package:planer_treningow/domain/set_pattern/pyramid_draft.dart';
import 'package:planer_treningow/domain/set_pattern/set_pattern.dart';
import 'package:planer_treningow/domain/set_result.dart';
import 'package:planer_treningow/domain/side_sets.dart';
import 'package:planer_treningow/domain/strength_model.dart';
import 'package:planer_treningow/domain/taper.dart';
import 'package:planer_treningow/domain/week_change.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/domain/workout_session.dart';
import 'package:planer_treningow/domain/workout_variant.dart';

final _today = DateTime(2026, 12, 25, 18);
final _throwsInvalid = throwsA(isA<ValidationException>());

PatternSet _row(int min, double share, {int? max, int? rir, bool a = false}) =>
    PatternSet(
      reps: IntRange(min, max ?? min),
      share: share,
      reserve: rir,
      isAmrap: a,
    );

/// 8 × 60%, 5 × 75%, 3 × 90%, top set 3–5 powt., 6–8 × 90%, 10–12 × 80%.
Pyramid _pyramid({
  int? topReserve = 1,
  bool isTopAmrap = false,
  List<PatternSet>? before,
  List<PatternSet>? after,
}) => Pyramid(
  before: before ?? [_row(8, 0.6), _row(5, 0.75), _row(3, 0.9)],
  topReserve: topReserve,
  isTopAmrap: isTopAmrap,
  after:
      after ?? [_row(6, 0.9, max: 8, rir: 2), _row(10, 0.8, max: 12, rir: 2)],
);

StrengthExercise _squat({
  Pyramid? pyramid,
  IntRange? reps,
  bool perSide = false,
  SideSets? sideSets,
  bool tracksWeight = true,
  bool usesBodyweight = false,
  List<int> reserve = const [],
  RampUp? rampUp,
  List<WeekChange> changes = const [],
}) => StrengthExercise(
  name: 'Przysiad',
  reps: reps ?? IntRange(3, 5),
  pattern: pyramid ?? _pyramid(),
  perSide: perSide,
  sideSets: sideSets,
  tracksWeight: tracksWeight,
  usesBodyweight: usesBodyweight,
  reserveTargets: reserve,
  rampUp: rampUp,
  changes: changes,
);

SetResult _set(int reps, double? kg, {int? rir, Side? side}) => SetResult(
  measure: Measure.reps,
  value: reps,
  weightKg: kg,
  reserve: rir,
  side: side,
);

/// Wyniki całej piramidy z top setem [top] powt. × [topKg] kg.
List<SetResult> _results({int top = 5, double topKg = 100, int rir = 1}) => [
  _set(8, 60),
  _set(5, 75),
  _set(3, 90),
  _set(top, topKg, rir: rir),
  _set(7, 90, rir: 2),
  _set(11, 80, rir: 2),
];

CompletedWorkout _done(int daysAgo, Exercise planned, List<SetResult> results) {
  final day = _today.subtract(Duration(days: daysAgo));
  return CompletedWorkout(
    workoutName: 'A',
    startedAt: day,
    finishedAt: day.add(const Duration(hours: 1)),
    logs: [
      ExerciseLog(
        exerciseName: planned.name,
        exercise: planned,
        results: results,
      ),
    ],
  );
}

PreviousPerformance _previous(
  Exercise exercise,
  List<CompletedWorkout> workouts, {
  WorkoutVariant? variant,
}) => const ProgressionAdvisor(ClassicModel()).previousFor(
  TrainingHistory(workouts),
  exercise,
  today: _today,
  variant: variant,
)!;

StrengthExercise _reread(StrengthExercise exercise) =>
    exerciseFromFields(JsonFields(exerciseToJson(exercise)))
        as StrengthExercise;

void main() {
  group('Zapis', () {
    test('części stoją po kolei, a liczba serii wynika z wierszy', () {
      final squat = _squat();
      expect(squat.sets, 6);
      expect(squat.prescriptionParts, [
        '8 × 60%, 5 × 75%, 3 × 90%',
        '3–5 powt.',
        '6–8 × 90%, 10–12 × 80%',
      ]);
      expect(
        _squat(perSide: true).prescription,
        '8 × 60%, 5 × 75%, 3 × 90% + 3–5 powt. + '
        '6–8 × 90%, 10–12 × 80% na stronę',
      );
      expect(squat.techniqueName, 'Piramida');
      expect(squat.explanations.single.title, 'Piramida');
      expect(
        _squat(pyramid: _pyramid(before: [])).prescriptionParts.first,
        '3–5 powt.',
      );
    });

    test('każda seria zna swój cel, miejsce i RIR', () {
      final squat = _squat();
      expect([0, 3, 4, 5].map(squat.targetFor), [
        '8 powt.',
        '3–5 powt.',
        '6–8 powt.',
        '10–12 powt.',
      ]);
      expect([2, 3, 4].map(squat.placeOf), SetPlace.values);
      expect([2, 3, 4].map(squat.setLabel), [
        'w górę',
        'top set',
        'po top secie',
      ]);
      expect([0, 3, 5].map(squat.reserveForSet), [null, 1, 2]);
      expect([0, 3, 5].map(squat.suggestedValueFor), [8, 3, 10]);
      expect(squat.setsBeforeTop, 3);
    });

    test('o RIR pyta w każdej serii, o ile plan go gdzieś podaje', () {
      expect(_squat().asksReserve(0), isTrue);
      final without = _squat(
        pyramid: _pyramid(topReserve: null, after: [_row(8, 0.8)]),
      );
      expect(without.asksReserve(3), isFalse);
      expect(without.reserveText, '');
    });

    test('RIR w skrócie: wszystkie serie albo sam top set', () {
      expect(_squat().reserveText, '1 w top secie');
      final full = _pyramid(
        before: [_row(8, 0.6, rir: 5)],
        isTopAmrap: true,
        after: [_row(8, 0.8, rir: 2)],
      );
      expect(_squat(pyramid: full).reserveText, '5-A-2');
      expect(_squat(pyramid: full).isAmrapSet(1), isTrue);
      expect(_squat(pyramid: full).reserveForSet(1), 0);
    });

    test('odrzuca liczby bez sensu', () {
      expect(() => _pyramid(before: [], after: []), _throwsInvalid);
      expect(() => _row(5, 0.05), _throwsInvalid);
      expect(() => _row(5, 1.01), _throwsInvalid);
      expect(() => _row(5, double.nan), _throwsInvalid);
      expect(() => _row(5, 0.5, rir: -1), _throwsInvalid);
      expect(
        () => _pyramid(before: [for (var i = 0; i < 18; i++) _row(5, 0.5)]),
        _throwsInvalid,
      );
      // Same granice są jeszcze w porządku.
      expect(_row(5, 0.1).share, 0.1);
      expect(_row(5, 1, rir: 0).reserve, 0);
      expect(
        _pyramid(before: [for (var i = 0; i < 17; i++) _row(5, 0.5)]).setCount,
        Pyramid.maxSets,
      );
      expect(() => _squat(tracksWeight: false), _throwsInvalid);
      expect(() => _squat(reserve: const [1]), _throwsInvalid);
      expect(() => _squat(rampUp: RampUp.parse('6 @ 60%')), _throwsInvalid);
      expect(
        () => _squat(perSide: true, sideSets: SideSets(left: 5, right: 6)),
        _throwsInvalid,
      );
    });
  });

  group('Ciężar', () {
    test('serie przed top setem liczą się z planowanego', () {
      final squat = _squat();
      expect(squat.loadAfter([], 0, targetKg: 100), 60);
      expect(squat.loadAfter([_set(8, 60)], 1, targetKg: 100), 75);
      expect(
        squat.loadAfter(
          [_set(8, 60), _set(5, 75), _set(3, 90)],
          3,
          targetKg: 102.5,
        ),
        102.5,
      );
      expect(squat.loadAfter([], 0), isNull);
    });

    test('bez planowanego top setu wynika on z pierwszej serii', () {
      final squat = _squat();
      expect(squat.loadAfter([_set(8, 60)], 1), 75);
      expect(squat.loadAfter([_set(8, 60)], 3), 100);
      // Seria bez ciężaru niczego nie mówi.
      expect(squat.loadAfter([_set(8, null)], 1), isNull);
    });

    test('serie po top secie liczą się z tego, który wyszedł', () {
      final done = _results(topKg: 95).take(4).toList();
      expect(_squat().loadAfter(done, 4, targetKg: 100), 85);
      expect(_squat().loadAfter(done, 5, targetKg: 100), 75);
      expect(
        _squat().derivedLoadNote(4, 85),
        '10% lżej niż najcięższa dzisiejsza seria: 85 kg',
      );
      expect(_squat().derivedLoadNote(3, 95), isNull);
    });

    test('ten sam procent idzie za poprzednią serią, inny za top setem', () {
      final equal = _squat(
        pyramid: _pyramid(after: [_row(8, 0.8), _row(8, 0.8), _row(8, 0.7)]),
      );
      // Ćwiczący zmienił pierwszą lżejszą serię z 80 na 75 kg.
      final done = [..._results().take(4), _set(8, 75)];
      expect(equal.loadAfter(done, 5), 75);
      expect(equal.derivedLoadNote(5, 75), isNull);
      expect(equal.loadAfter([...done, _set(8, 75)], 6), 70);
    });

    test('z jedną serią w drodze top set też ma ciężar z góry', () {
      final short = _squat(pyramid: _pyramid(before: [_row(5, 0.8)]));
      expect(short.usesTargetWeight, isTrue);
      expect(short.loadAfter([], 0, targetKg: 100), 80);
      expect(short.loadAfter([_set(5, 80)], 1, targetKg: 100), 100);
      expect(short.loadAfter([_set(5, 80)], 1), 100);
      // Bez serii w drodze najcięższa jest pierwsza, a jej ciężar wybiera
      // ćwiczący.
      final topFirst = _squat(pyramid: _pyramid(before: []));
      expect(topFirst.usesTargetWeight, isFalse);
      expect(topFirst.loadAfter([], 0, targetKg: 100), isNull);
    });

    test('po ostatniej serii nie ma już czego liczyć', () {
      final squat = _squat();
      expect(squat.loadAfter(_results(), 5), isNotNull);
      expect(squat.loadAfter(_results(), 6, targetKg: 100), isNull);
    });

    test('z masą ciała procent liczy się od całości', () {
      final pullUp = _squat(usesBodyweight: true);
      // 90% z 80 + 40 kg to 108, czyli 27,5 kg obciążenia.
      expect(pullUp.loadAfter([], 2, targetKg: 40, bodyWeightKg: 80), 27.5);
      // Poniżej masy ciała zostaje samo ciało.
      expect(pullUp.loadAfter([], 0, targetKg: 40, bodyWeightKg: 80), 0);
    });

    test('każda strona ma swój top set', () {
      final split = _squat(
        perSide: true,
        pyramid: _pyramid(before: [_row(5, 0.75)], after: [_row(8, 0.8)]),
      );
      final done = [
        _set(5, 15, side: Side.left),
        _set(5, 15, side: Side.right),
        _set(5, 20, side: Side.left),
        _set(5, 25, side: Side.right),
      ];
      expect(split.loadAfter(done, 2, side: Side.left), 15);
      expect(split.loadAfter(done, 2, side: Side.right), 20);
    });

    test('seria na 100% ma ten sam ciężar co top set', () {
      final flat = _squat(pyramid: _pyramid(after: [_row(3, 1), _row(5, 0.9)]));
      expect(flat.loadAfter(_results().take(4).toList(), 4), 100);
      // „0% lżej” nic by nie mówiło.
      expect(flat.derivedLoadNote(4, 100), isNull);
      expect(flat.derivedLoadNote(5, 90), startsWith('10% lżej'));
    });
  });

  group('Progresja', () {
    test('decyduje tylko top set', () {
      final squat = _squat();
      expect(squat.isFullyDone(_results()), isTrue);
      expect(squat.isFullyDone(_results(top: 4)), isFalse);
      expect(squat.isFullyDone(_results(rir: 0)), isFalse);
      // Bez dokończonych lżejszych serii top set i tak wyszedł.
      expect(squat.isFullyDone(_results().take(4).toList()), isTrue);
      expect(squat.isFullyDone(_results().take(3).toList()), isFalse);
      expect(squat.leadingResults, 1);
      expect(_squat(perSide: true).leadingResults, 2);
      expect(squat.progressReason, 'poprzednio top set na górze zakresu');
    });

    test('skok dotyczy ciężaru top setu', () {
      final previous = _previous(_squat(), [_done(3, _squat(), _results())]);
      expect(previous.advice!.kind, AdviceKind.increase);
      expect(previous.suggestedWeight(3), 102.5);
    });

    test('dwa treningi poniżej zakresu obniżają ciężar', () {
      final previous = _previous(_squat(), [
        _done(3, _squat(), _results(top: 2)),
        _done(6, _squat(), _results(top: 2)),
      ]);
      expect(previous.advice!.kind, AdviceKind.decrease);
    });

    test('ciężar do RIR bierze RIR top setu, a nie pierwszej serii', () {
      final heavy = _squat(reps: IntRange.exactly(3));
      expect(heavy.effectiveProgression, ProgressionMode.loadToReserve);
      final previous = _previous(heavy, [
        _done(3, heavy, _results(top: 3).take(4).toList()),
      ]);
      // 3 powt. z RIR 1 na 100 kg znaczy znów 100 kg.
      expect(previous.advice!.loadKg, 100);
      expect(previous.suggestedWeight(heavy.setsBeforeTop), 100);
    });

    test('porównuje się piramidy z tymi samymi powtórzeniami', () {
      final squat = _squat();
      final lighter = _squat(
        pyramid: _pyramid(
          before: [_row(8, 0.5), _row(5, 0.7), _row(3, 0.85)],
          after: [_row(6, 0.85, max: 8)],
        ),
      );
      expect(squat.hasSameGoalAs(lighter), isTrue);
      expect(
        squat.hasSameGoalAs(_squat(pyramid: _pyramid(before: [_row(8, 0.6)]))),
        isFalse,
      );
      expect(
        squat.hasSameGoalAs(
          _squat(
            pyramid: _pyramid(
              before: [_row(8, 0.6), _row(6, 0.75), _row(3, 0.9)],
            ),
          ),
        ),
        isFalse,
      );
      expect(
        squat.hasSameGoalAs(
          StrengthExercise(name: 'Przysiad', reps: IntRange(3, 5)),
        ),
        isFalse,
      );
    });

    test('1RM liczy się z top setu, a nie z lekkich serii', () {
      final entry = TrainingHistory([_done(3, _squat(), _results())])
          .exercises
          .single
          .latest;
      expect(entry.estimatedOneRepMaxKg, estimateOneRepMax(100, 5, reserve: 1));
      expect(StrengthSample.of(entry)!.plannedReserve, 1);
    });

    test('korekta w trakcie tylko między takimi samymi seriami', () {
      SetCorrection? after(StrengthExercise exercise, List<SetResult> today) =>
          const SetCorrector().after(
            exercise: exercise,
            today: today,
            nextSetIndex: today.length,
          );
      final squat = _squat(
        pyramid: _pyramid(
          before: [_row(5, 0.6, rir: 5), _row(5, 0.6, rir: 5)],
          after: [_row(8, 0.8, rir: 3), _row(8, 0.8, rir: 3), _row(6, 0.8)],
        ),
      );
      final done = [
        _set(5, 60, rir: 1),
        _set(5, 60, rir: 1),
        _set(5, 100, rir: 1),
        _set(8, 80, rir: 0),
      ];
      expect(after(squat, done.take(1).toList()), isNull);
      expect(after(squat, done.take(2).toList()), isNull);
      expect(after(squat, done.take(3).toList()), isNull);
      expect(after(squat, done)!.weightKg, lessThan(80));
      expect(after(squat, [...done, _set(8, 80, rir: 0)]), isNull);
    });

    test('RIR lekkich serii nie zgłasza spadku', () {
      final squat = _squat(
        pyramid: _pyramid(
          before: [_row(8, 0.6, rir: 5), _row(5, 0.75, rir: 5)],
        ),
      );
      List<SetResult> results(int light, int heavy) => [
        _set(8, 60, rir: light),
        _set(5, 75, rir: light),
        _set(5, 100, rir: heavy),
        _set(7, 90, rir: heavy + 1),
        _set(11, 80, rir: heavy + 1),
      ];
      List<AssistantSignal> signals(int light, int heavy) {
        final workouts = [
          for (final day in [1, 4]) _done(day, squat, results(light, heavy)),
        ];
        return const SignalFinder().after(
          workouts.first,
          TrainingHistory(workouts),
        );
      }

      expect(signals(2, 1), isEmpty);
      expect(signals(5, 0).single.kind, SignalKind.decline);
    });
  });

  group('Mniej pracy', () {
    test('ubywa serii po top secie, a droga do niego zostaje', () {
      final long = _squat(
        pyramid: _pyramid(
          after: [
            for (final share in [0.9, 0.85, 0.8]) _row(8, share, rir: 2),
          ],
        ),
      );
      final lighter = LighterWeek.lighten(long) as StrengthExercise;
      expect(lighter.prescriptionParts, [
        '8 × 60%, 5 × 75%, 3 × 90%',
        '3–5 powt.',
        '8 × 90%',
      ]);
      expect([0, 3, 4].map(lighter.reserveForSet), [null, 3, 4]);

      final tapered = Taper.taper(long) as StrengthExercise;
      expect(tapered.sets, 5);
      expect([3, 4].map(tapered.reserveForSet), [1, 2]);
      expect(Taper.light(long).sets, 5);
      expect(Comeback.trimExercise(long).sets, 6);
    });

    test('seria do upadku znika z lżejszego tygodnia i taperu', () {
      final toFailure = _squat(pyramid: _pyramid(isTopAmrap: true));
      final lighter = LighterWeek.lighten(toFailure) as StrengthExercise;
      expect(lighter.isAmrapSet(3), isFalse);
      expect(lighter.reserveForSet(3), 2);
      final tapered = Taper.taper(toFailure) as StrengthExercise;
      expect(tapered.isAmrapSet(3), isFalse);
      expect(tapered.reserveForSet(3), Taper.amrapReserve);
    });

    test('bez serii w drodze zostaje choć jedna lżejsza', () {
      final short = _squat(
        pyramid: _pyramid(before: [], after: [_row(8, 0.8)]),
      );
      expect(short.copyWith(sets: 1).sets, 2);
      expect(_squat().copyWith(sets: 1).sets, 4);
    });

    test('lżejszy tydzień liczy ciężar top setu z 1RM', () {
      final lighter = LighterWeek.lighten(_squat());
      final previous = _previous(lighter, [
        _done(3, _squat(), _results()),
      ], variant: WorkoutVariant.lighter);
      // 100 kg × (5 + 1) to 1RM 120 kg, a 5 powt. z RIR 3 to 94,7 kg.
      expect(previous.advice!.loadKg, 92.5);
    });
  });

  group('Zmiany w kolejnych tygodniach', () {
    final harder = WeekChange(
      fromWeek: 3,
      range: IntRange(2, 4),
      pattern: _pyramid(before: [_row(5, 0.7), _row(2, 0.9)], topReserve: 0),
    );

    test('zmienia całą piramidę', () {
      final changed = _squat(changes: [harder]).inWeek(3) as StrengthExercise;
      expect(changed.sets, 5);
      expect(changed.reps, IntRange(2, 4));
      expect(changed.reserveForSet(2), 0);
      expect(_squat(changes: [harder]).inWeek(2).sets, 6);
      expect(
        harder.describe(),
        '5 × 70%, 2 × 90% + 2–4 powt. + 6–8 × 90%, 10–12 × 80%, '
        'RIR 0 w top secie',
      );
    });

    test('nie pasuje do innego układu ani zwykłego ćwiczenia', () {
      expect(
        () => StrengthExercise(
          name: 'A',
          reps: IntRange(3, 5),
          changes: [harder],
        ),
        _throwsInvalid,
      );
      expect(
        () => StrengthExercise(
          name: 'A',
          reps: IntRange(3, 5),
          sets: 4,
          tracksWeight: true,
          pattern: BackOff(reps: IntRange(6, 8), reduction: 0.1),
          changes: [harder],
        ),
        _throwsInvalid,
      );
    });

    test('zapis do pliku wraca bez zmian', () {
      final squat = _squat(
        pyramid: _pyramid(
          before: [_row(8, 0.6, rir: 5)],
          isTopAmrap: true,
          after: [_row(8, 0.725, a: true)],
        ),
        changes: [harder],
      );
      final read = _reread(squat);
      expect(read.pattern, squat.pattern);
      // Równe są tylko takie same: różnica w jednej serii wystarcza.
      expect(_pyramid(), _pyramid());
      expect(
        _pyramid(before: [_row(8, 0.6), _row(5, 0.75), _row(3, 0.85)]),
        isNot(_pyramid()),
      );
      expect(read.changes.single.pattern, harder.pattern);
      expect(read.sets, 3);
      expect(read.hasAmrap, squat.hasAmrap);
      expect(codeVersionFor(squat), 5);
    });
  });

  group('Trening', () {
    test('ciężar docelowy to ciężar top setu', () {
      final session = WorkoutSession(
        workout: Workout(name: 'A', mainExercises: [_squat()]),
        startedAt: _today,
      )..setTargetWeight(0, 100);
      expect(session.targetWeightFor(0), 100);
      expect(() => session.setTargetWeight(0, 0), _throwsInvalid);
      _results().forEach((result) => session.logSet(0, result));
      expect(session.isStepComplete(0), isTrue);
      expect(session.isComplete, isTrue);
      expect(session.setProgress, (done: 6, planned: 6));
    });
  });

  group('Szkic w kreatorze', () {
    test('czyta komórki i wraca do nich', () {
      final draft = PyramidDraft.of(_pyramid(), IntRange(3, 5));
      expect(
        draft.toString(),
        '8 60% , 5 75% , 3 90% , 3-5 100% 1, '
        '6-8 90% 2, 10-12 80% 2',
      );
      final (:reps, :pyramid) = draft.read();
      expect(reps, IntRange(3, 5));
      expect(pyramid, _pyramid());
      expect(draft.shares, [0.6, 0.75, 0.9, 1, 0.9, 0.8]);
      expect(draft.setCount, 6);
    });

    test('błędna komórka zgłasza krótki błąd', () {
      expect(() => PatternSetDraft.readReps('8-6'), _throwsInvalid);
      expect(() => PatternSetDraft.readReps('100'), _throwsInvalid);
      expect(() => PatternSetDraft.readReps(''), _throwsInvalid);
      expect(() => PatternSetDraft.readShare('9'), _throwsInvalid);
      expect(() => PatternSetDraft.readShare('101'), _throwsInvalid);
      expect(PatternSetDraft.readShare('72,5'), 0.725);
      expect(PatternSetDraft.readShare('10'), 0.1);
      expect(PatternSetDraft.readShare('100'), 1);
      expect(PatternSetDraft.readReps('99'), IntRange.exactly(99));
      final empty = PyramidDraft(
        before: [PatternSetDraft()],
        top: PatternSetDraft(reps: '5', reserve: 'A'),
        after: const [],
      );
      expect(empty.shares, [null, 1]);
      expect(empty.read, throwsA(isA<CellException>()));
      final read = empty
          .copyWith(
            before: [PatternSetDraft(reps: '5', percent: '80')],
          )
          .read();
      expect(read.pyramid.isTopAmrap, isTrue);
      expect(read.pyramid.before.single.reserve, isNull);
    });
  });
}
