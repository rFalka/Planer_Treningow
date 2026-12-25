import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/data/json_fields.dart';
import 'package:planer_treningow/data/plan_json.dart';
import 'package:planer_treningow/domain/comeback.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/lighter_week.dart';
import 'package:planer_treningow/domain/progress.dart';
import 'package:planer_treningow/domain/progression.dart';
import 'package:planer_treningow/domain/ramp_up.dart';
import 'package:planer_treningow/domain/set_result.dart';
import 'package:planer_treningow/domain/strength_model.dart';
import 'package:planer_treningow/domain/taper.dart';
import 'package:planer_treningow/domain/tempo.dart';
import 'package:planer_treningow/domain/week_change.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/domain/workout_session.dart';
import 'package:planer_treningow/domain/workout_variant.dart';

final _today = DateTime(2026, 12, 25, 18);
final _throwsInvalid = throwsA(isA<ValidationException>());

/// 30 powt. w najwyżej 4 seriach.
RepTotalExercise _row({
  int total = 30,
  int sets = 4,
  bool perSide = false,
  Side? startSide,
  bool tracksWeight = true,
  List<int> reserve = const [],
  Set<int> amrap = const {},
  RampUp? rampUp,
  Tempo? tempo,
  String? group,
  List<WeekChange> changes = const [],
}) => RepTotalExercise(
  name: 'Wiosłowanie',
  total: total,
  sets: sets,
  perSide: perSide,
  startSide: startSide,
  tracksWeight: tracksWeight,
  reserveTargets: reserve,
  amrapSets: amrap,
  rampUp: rampUp,
  tempo: tempo,
  group: group,
  changes: changes,
);

SetResult _set(int reps, {double? kg = 60, int? rir, Side? side}) => SetResult(
  measure: Measure.reps,
  value: reps,
  weightKg: kg,
  reserve: rir,
  side: side,
);

List<SetResult> _sets(List<int> reps, {int? rir}) => [
  for (final count in reps) _set(count, rir: rir),
];

/// Serie na zmianę lewą i prawą stroną.
List<SetResult> _sides(List<(Side, int)> sets) => [
  for (final (side, reps) in sets) _set(reps, side: side),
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

WeightAdvice? _advice(
  Exercise exercise,
  List<SetResult> last, {
  Exercise? planned,
  WorkoutVariant? variant,
}) => const ProgressionAdvisor(ClassicModel())
    .previousFor(
      TrainingHistory([_done(3, planned ?? exercise, last)]),
      exercise,
      today: _today,
      variant: variant,
    )!
    .advice;

WorkoutSession _session(List<Exercise> exercises) => WorkoutSession(
  workout: Workout(name: 'A', mainExercises: exercises),
  startedAt: _today,
);

void main() {
  const left = Side.left;
  const right = Side.right;

  group('Zapis', () {
    test('cel to suma, a serie są limitem', () {
      expect(_row().prescription, '30 powt. w maks. 4 seriach');
      expect(_row(sets: 1).prescription, '30 powt. w 1 serii');
      expect(
        _row(perSide: true).prescription,
        '30 powt. na stronę w maks. 4 seriach',
      );
      expect(_row().goal, '30 powt. łącznie');
      expect(_row().techniqueName, 'Suma powtórzeń');
      expect(_row().suggestedValue, 8);
      expect(_row(tempo: Tempo.parse('20x1')).manner, 'tempo 20x1');
      expect(_row(tempo: Tempo.parse('20x1')).explanations, hasLength(2));
    });

    test('odrzuca liczby bez sensu', () {
      expect(() => _row(total: 3), _throwsInvalid);
      expect(() => _row(total: 1000), _throwsInvalid);
      expect(
        () => _row(tracksWeight: false, rampUp: RampUp.parse('5 @ 50%')),
        _throwsInvalid,
      );
    });

    test('RIR z planu obowiązuje też ponad limit', () {
      final row = _row(reserve: [2, 2, 1, 0], amrap: {3});
      expect([0, 2, 3, 5].map(row.reserveForSet), [2, 1, 0, 0]);
      expect([2, 3, 6].map(row.isAmrapSet), [false, true, true]);
      expect(_row(reserve: [1]).reserveForSet(7), 1);
    });

    test('zapis do pliku wraca bez zmian', () {
      final change = WeekChange(fromWeek: 3, sets: 5, total: 40);
      final row = _row(
        reserve: [1],
        rampUp: RampUp.parse('6 @ 60%'),
        tempo: Tempo.parse('20x1'),
        changes: [change],
      );
      final read = exerciseFromFields(
        JsonFields(exerciseToJson(row)),
      ) as RepTotalExercise;
      expect(read.total, 30);
      expect(read.sets, 4);
      expect(read.tempo.toString(), '20x1');
      expect(read.rampUp.toString(), '6 @ 60%');
      expect(read.changes.single.total, 40);
      expect(read.hasSameGoalAs(row), isTrue);
      expect(codeVersionFor(row), 5);
    });
  });

  group('Przebieg', () {
    test('kończy się po zebraniu sumy, a nie po limicie serii', () {
      final row = _row();
      expect(row.isComplete(_sets([10, 10, 9])), isFalse);
      expect(row.isComplete(_sets([10, 10, 10])), isTrue);
      expect(row.isComplete(_sets([8, 7, 6, 5])), isFalse);
      expect(row.isComplete(_sets([8, 7, 6, 5, 5])), isTrue);
      expect(row.remaining(_sets([10, 25])), 0);
    });

    test('mówi, która seria i ile zostało', () {
      final row = _row();
      expect(row.describeNextSet([]), 'Seria 1 · zostało 30 z 30 powt.');
      expect(
        row.describeNextSet(_sets([12])),
        'Seria 2 · zostało 18 z 30 powt.',
      );
    });

    test('proponuje resztę podzieloną na serie do limitu', () {
      final row = _row();
      expect(row.suggestNext([]), 8);
      expect(row.suggestNext(_sets([12])), 6);
      expect(row.suggestNext(_sets([12, 10, 5])), 3);
      // Ponad limitem zostaje cała reszta.
      expect(row.suggestNext(_sets([5, 5, 5, 5])), 10);
      expect(row.suggestNext([], previous: 12), 12);
      expect(row.suggestNext(_sets([12, 12]), previous: 10), 6);
    });

    test('liczba serii w postępie treningu rośnie z tym, co zostało', () {
      final row = _row();
      expect(row.expectedSets([]), 4);
      expect(row.expectedSets(_sets([10, 10, 10])), 3);
      expect(row.expectedSets(_sets([5, 5, 5, 5])), 5);
      expect(row.expectedSets(_sets([5, 5, 5, 5, 10])), 5);
    });

    test('strony mogą skończyć w różnej liczbie serii', () {
      final row = _row(total: 20, perSide: true);
      final sets = _sides([
        (left, 10),
        (right, 8),
        (left, 10),
        (right, 7),
        (right, 5),
      ]);
      List<SetResult> first(int count) => sets.take(count).toList();
      expect(row.pendingSide(first(0)), isNull);
      expect(row.pendingSide(first(1)), right);
      expect(row.pendingSide(first(2)), isNull);
      expect(row.pendingSide(first(3)), right);
      expect(row.pendingSide(first(4)), isNull);
      expect(row.soloSide(first(2)), isNull);
      expect(row.soloSide(first(4)), right);
      expect([0, 1, 2, 3, 4, 5].map((n) => row.setsIn(first(n))), [
        0, 0, 1, 1, 2, 3, //
      ]);
      expect(row.isComplete(first(4)), isFalse);
      expect(row.isComplete(sets), isTrue);
      expect(row.remaining(first(4), side: right), 5);
      expect(
        row.describeNextSet(first(4), side: right),
        'Seria 3 · zostało 5 z 20 powt.',
      );
    });

    test('jedno brakujące powtórzenie też trzeba zrobić', () {
      final row = _row(total: 10, perSide: true);
      final sets = _sides([(left, 5), (right, 9), (left, 5)]);
      expect(row.remaining(sets, side: right), 1);
      expect(row.pendingSide(sets), right);
      expect(row.isComplete(sets), isFalse);
      expect(row.isComplete([...sets, _set(1, side: right)]), isTrue);
    });

    test('trening pilnuje strony, która jeszcze została', () {
      final session = _session([_row(total: 10, perSide: true)]);
      session
        ..logSet(0, _set(10, side: left))
        ..logSet(0, _set(6, side: right));
      expect(session.startSideFor(0), right);
      expect(
        () => session.logSet(0, _set(4, side: left)),
        throwsA(isA<SessionStateException>()),
      );
      session.logSet(0, _set(4, side: right));
      expect(session.isStepComplete(0), isTrue);
      expect(
        () => session.logSet(0, _set(4, side: right)),
        throwsA(isA<SessionStateException>()),
      );
      expect(session.completedSets, 2);
      expect(session.isComplete, isTrue);
    });

    test('w superserii robi się ją do końca na zmianę z drugim', () {
      final session = _session([
        _row(total: 20, sets: 2, group: 'S'),
        StrengthExercise(
          name: 'Pompki',
          reps: IntRange(8, 10),
          sets: 2,
          group: 'S',
        ),
      ]);
      SetResult pushUp() => SetResult(measure: Measure.reps, value: 9);
      session
        ..logSet(0, _set(8))
        ..logSet(1, pushUp())
        ..logSet(0, _set(7))
        ..logSet(1, pushUp());
      expect(session.stepAfterSet(1), 0);
      session.logSet(0, _set(5));
      expect(session.isComplete, isTrue);
      expect(session.setProgress, (done: 5, planned: 5));
    });
  });

  group('Ciężar', () {
    test('rośnie po zmieszczeniu się w limicie', () {
      final advice = _advice(_row(), _sets([10, 8, 7, 5]))!;
      expect(advice.kind, AdviceKind.increase);
      expect(advice.note, '+2,5 kg: poprzednio cała suma w limicie serii');
      expect(_advice(_row(), _sets([10, 10, 10]))!.kind, AdviceKind.increase);
    });

    test('zostaje, gdy zabrakło serii albo powtórzeń', () {
      expect(
        _advice(_row(), _sets([8, 7, 6, 5, 4]))!.note,
        'Ten sam ciężar: poprzednio 5 serii przy limicie 4',
      );
      expect(
        _advice(_row(), _sets([8, 7]))!.note,
        'Ten sam ciężar: poprzednio zabrakło powtórzeń do sumy',
      );
      expect(
        _advice(_row(reserve: [2]), _sets([10, 10, 10], rir: 1))!.note,
        'Ten sam ciężar: poprzednio RIR był niższy niż w planie albo go nie '
        'podano',
      );
      final kept = _advice(_row(), _sets([8, 7]))!;
      expect(kept.weightAfter(60), 60);
    });

    test('inna suma to inny cel, a inny limit nie', () {
      expect(_row().hasSameGoalAs(_row(sets: 3)), isTrue);
      expect(_row().hasSameGoalAs(_row(total: 24)), isFalse);
      expect(_row().hasSameGoalAs(_row(perSide: true)), isFalse);
      expect(
        _row().hasSameGoalAs(
          StrengthExercise(name: 'Wiosłowanie', reps: IntRange.exactly(30)),
        ),
        isFalse,
      );
    });

    test('serie liczą się do 1RM', () {
      final entry = TrainingHistory([
        _done(3, _row(), _sets([10, 8, 7, 5], rir: 1)),
      ]).exercises.single.latest;
      expect(entry.countsForOneRepMax, isTrue);
      expect(entry.estimatedOneRepMaxKg, estimateOneRepMax(60, 10, reserve: 1));
    });
  });

  group('Mniej pracy', () {
    test('ubywa serii i powtórzeń po równo, a RIR rośnie', () {
      final lighter = LighterWeek.lighten(_row(reserve: [1]));
      expect(lighter.prescription, '15 powt. w maks. 2 seriach');
      expect(lighter.reserveTargets, [3]);
      expect(Taper.taper(_row(reserve: [1])).reserveTargets, [1]);
      expect(
        Comeback.trimExercise(_row()).prescription,
        '23 powt. w maks. 3 seriach',
      );
      expect(
        LighterWeek.lighten(_row(total: 25, sets: 1)).prescription,
        '13 powt. w 1 serii',
      );
    });

    test('ciężar na lżejszy tydzień liczy się z 1RM', () {
      final plan = _row(reserve: [1]);
      final advice = _advice(
        LighterWeek.lighten(plan),
        _sets([10, 8, 7, 5], rir: 1),
        planned: plan,
        variant: WorkoutVariant.lighter,
      )!;
      // 60 kg × 10 z RIR 1 to 1RM 82 kg, a 8 powt. z RIR 3 to 60 kg.
      expect(advice.loadKg, 60);
      expect(advice.note, contains('8 powt. przy RIR 3'));
    });

    test('zmiana tygodniowa samej liczby serii zostawia sumę', () {
      final row = _row(changes: [WeekChange(fromWeek: 2, sets: 3)]);
      expect(row.inWeek(2).prescription, '30 powt. w maks. 3 seriach');
      final both = WeekChange(fromWeek: 2, sets: 5, total: 40);
      expect(
        _row(changes: [both]).inWeek(2).prescription,
        '40 powt. w maks. 5 seriach',
      );
      expect(both.describe(), '40 powt. w maks. 5 seriach');
      expect(WeekChange(fromWeek: 2, total: 40).describe(), '40 powt. łącznie');
      expect(
        () => _row(changes: [WeekChange(fromWeek: 2, range: IntRange(3, 5))]),
        _throwsInvalid,
      );
    });
  });
}
