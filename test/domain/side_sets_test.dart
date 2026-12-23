import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/data/history_repository.dart';
import 'package:planer_treningow/data/json_fields.dart';
import 'package:planer_treningow/data/plan_json.dart';
import 'package:planer_treningow/data/session_json.dart';
import 'package:planer_treningow/domain/comeback.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/language.dart';
import 'package:planer_treningow/domain/lighter_week.dart';
import 'package:planer_treningow/domain/progress.dart';
import 'package:planer_treningow/domain/progression.dart';
import 'package:planer_treningow/domain/set_correction.dart';
import 'package:planer_treningow/domain/set_result.dart';
import 'package:planer_treningow/domain/side_sets.dart';
import 'package:planer_treningow/domain/strength_model.dart';
import 'package:planer_treningow/domain/taper.dart';
import 'package:planer_treningow/domain/week_change.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/domain/workout_session.dart';

final _start = DateTime(2026, 12, 21, 12);
final _throwsInvalid = throwsA(isA<ValidationException>());
final _throwsState = throwsA(isA<SessionStateException>());

/// Przysiad bułgarski: prawa 3 serie, lewa 2.
StrengthExercise _squat({
  SideSets? sideSets,
  Side? startSide = Side.right,
  List<int> reserve = const [2],
  List<WeekChange> changes = const [],
}) => StrengthExercise(
  name: 'Split Squat',
  reps: IntRange(6, 8),
  sideSets: sideSets ?? SideSets(left: 2, right: 3),
  perSide: true,
  startSide: startSide,
  tracksWeight: true,
  reserveTargets: reserve,
  changes: changes,
);

SetResult _set(Side side, {int reps = 8, double? kg = 20, int? reserve = 2}) =>
    SetResult(
      measure: Measure.reps,
      value: reps,
      weightKg: kg,
      reserve: reserve,
      side: side,
    );

const _order = [Side.right, Side.left, Side.right, Side.left, Side.right];

WorkoutSession _session(StrengthExercise exercise) => WorkoutSession(
  startedAt: _start,
  workout: Workout(
    name: 'A',
    mainExercises: [
      exercise,
      StrengthExercise(name: 'Squat', reps: IntRange.exactly(5)),
    ],
  ),
);

CompletedWorkout _done(StrengthExercise exercise, List<SetResult> results) =>
    CompletedWorkout(
      workoutName: 'A',
      startedAt: _start,
      finishedAt: _start,
      logs: [
        ExerciseLog(
          exerciseName: exercise.name,
          exercise: exercise,
          results: results,
        ),
      ],
    );

void main() {
  group('różna liczba serii', () {
    test('zna stronę z większą liczbą serii i serie wspólne', () {
      final sets = SideSets(left: 2, right: 3);
      expect(sets.busier, Side.right);
      expect(sets.most, 3);
      expect(sets.shared, 2);
      expect(sets.total, 5);
      expect(SideSets(left: 4, right: 1).busier, Side.left);
    });

    test('zapisuje się od strony, która ma więcej serii', () {
      addTearDown(() => currentLanguage = Language.polish);
      expect('${SideSets(left: 2, right: 3)}', 'P: 3, L: 2');
      expect('${SideSets(left: 4, right: 3)}', 'L: 4, P: 3');
      currentLanguage = Language.english;
      expect('${SideSets(left: 2, right: 3)}', 'R: 3, L: 2');
    });

    test('po zmianie, która zrównuje strony, znika', () {
      final sets = SideSets(left: 2, right: 3);
      expect(sets.map((count) => count + 1), SideSets(left: 3, right: 4));
      expect(sets.map((_) => 2), isNull);
      expect(SideSets.orNull(left: 3, right: 3), isNull);
    });

    test('odrzuca stronę bez serii i strony równe', () {
      expect(() => SideSets(left: 0, right: 3), _throwsInvalid);
      expect(() => SideSets(left: 3, right: 3), _throwsInvalid);
    });
  });

  group('ćwiczenie', () {
    test('ma tyle serii, ile strona, która robi ich więcej', () {
      final exercise = _squat();
      expect(exercise.sets, 3);
      expect(exercise.setsOn(Side.left), 2);
      expect(exercise.setsOn(Side.right), 3);
      expect(exercise.setsOn(null), 3);
      expect(exercise.plannedResults, 5);
      expect(exercise.prescription, 'P: 3, L: 2 × 6–8 powt.');
    });

    test('osobny RIR podaje się na każdą serię tej strony', () {
      expect(_squat(reserve: const [3, 2, 1]).reserveForSet(2), 1);
      expect(() => _squat(reserve: const [3, 2]), _throwsInvalid);
    });

    test('bez podziału na strony jest odrzucane', () {
      expect(
        () => StrengthExercise(
          name: 'Squat',
          reps: IntRange.exactly(5),
          sideSets: SideSets(left: 2, right: 3),
        ),
        _throwsInvalid,
      );
    });

    test('kopia z samą liczbą serii zrównuje strony', () {
      final exercise = _squat();
      expect(exercise.copyWith(sets: 4).sideSets, isNull);
      expect(exercise.copyWith(sets: 4).plannedResults, 8);
      expect(exercise.copyWith(sideSets: SideSets(left: 1, right: 2)).sets, 2);
      expect(exercise.withGroup('A').sideSets, exercise.sideSets);
    });
  });

  group('trening', () {
    test('po wspólnych seriach zostaje sama prawa strona', () {
      final session = _session(_squat());
      for (final (index, side) in _order.indexed) {
        expect(session.isStepComplete(0), isFalse);
        expect(session.pendingSide(0), index.isOdd && index < 4 ? side : null);
        session.logSet(0, _set(side));
      }
      expect(session.isStepComplete(0), isTrue);
      expect(session.setsDoneIn(0), 3);
      expect(session.stepAfterSet(0), 1);
    });

    test('ostatniej serii nie da się zrobić drugą stroną', () {
      final session = _session(_squat(startSide: null));
      for (final side in _order.take(4)) {
        session.logSet(0, _set(side));
      }
      expect(session.startSideFor(0), Side.right);
      expect(() => session.logSet(0, _set(Side.left)), _throwsState);
      session.logSet(0, _set(Side.right));
      expect(session.undoLastSet(0).side, Side.right);
      expect(session.pendingSide(0), isNull);
    });

    test('plan zaczynający od słabszej strony nie blokuje dodatkowej', () {
      final session = _session(_squat(startSide: Side.left));
      for (final side in [Side.left, Side.right, Side.left, Side.right]) {
        session.logSet(0, _set(side));
      }
      session.logSet(0, _set(Side.right));
      expect(session.isStepComplete(0), isTrue);
    });

    test('wraca po zamknięciu aplikacji w środku ostatniej serii', () {
      final session = _session(_squat());
      for (final side in _order.take(4)) {
        session.logSet(0, _set(side));
      }
      final restored = sessionFromJson(
        sessionToJson((session: session, stepIndex: 0, savedAt: _start)),
      ).session;
      expect(restored.setsDoneIn(0), 2);
      expect(restored.startSideFor(0), Side.right);
      restored.logSet(0, _set(Side.right));
      expect(restored.isStepComplete(0), isTrue);
    });
  });

  group('historia', () {
    test('numeruje serie także za ostatnią wspólną', () {
      final log = _done(_squat(), [
        for (final side in _order) _set(side),
      ]).logs.single;
      expect(
        [for (var index = 0; index < 5; index++) log.setNumber(index)],
        [1, 1, 2, 2, 3],
      );
      expect(log.setCount, 3);
      expect(_done(_squat(), log.results).totalSets, 3);
    });

    test('każda strona porównuje się ze swoim wynikiem', () {
      final history = TrainingHistory([
        _done(_squat(), [
          for (final (index, side) in _order.indexed)
            _set(side, reps: 6 + index % 3, reserve: index),
        ]),
      ]);
      final previous = history.previousFor(_squat())!;
      expect(previous.resultFor(2, side: Side.right)!.reserve, 4);
      // Lewa nie miała trzeciej serii, więc wzorem jest jej druga.
      expect(previous.resultFor(2, side: Side.left)!.reserve, 3);
    });

    test('skok ciężaru wymaga wszystkich pięciu wyników', () {
      PreviousPerformance after(int results) => TrainingHistory([
        _done(_squat(), [for (final side in _order.take(results)) _set(side)]),
      ]).previousFor(_squat())!;
      expect(after(5).weightIncreaseKg, 2.5);
      expect(after(4).weightIncreaseKg, isNull);

      final advice = const ProgressionAdvisor(ClassicModel()).previousFor(
        TrainingHistory([
          _done(_squat(), [for (final side in _order) _set(side, kg: 60)]),
        ]),
        _squat(),
        today: _start.add(const Duration(days: 3)),
      );
      expect(advice!.advice!.kind, AdviceKind.increase);
    });
  });

  group('korekta w trakcie', () {
    test('przed samotną serią patrzy tylko na jej stronę', () {
      final correction = const SetCorrector().after(
        exercise: _squat(),
        today: [
          for (final (index, side) in _order.take(4).indexed)
            _set(side, reserve: index == 2 ? 5 : 2),
        ],
        nextSetIndex: 2,
      );
      expect(correction!.reason, 'Seria 2: RIR 5 zamiast 2');
      expect(correction.weightKg, 22.5);
    });

    test('słabszy wynik drugiej strony jej nie zmienia', () {
      final correction = const SetCorrector().after(
        exercise: _squat(),
        today: [
          for (final side in _order.take(4))
            _set(side, reserve: side == Side.left ? 0 : 2),
        ],
        nextSetIndex: 2,
      );
      expect(correction, isNull);
    });
  });

  group('mniej serii', () {
    final wide = _squat(
      sideSets: SideSets(left: 3, right: 5),
      reserve: const [2, 2, 2, 1, 1],
    );

    test('w lżejszym tygodniu obie strony tracą około połowy', () {
      final lighter = LighterWeek.lighten(wide);
      expect(lighter.sideSets, SideSets(left: 2, right: 3));
      expect(lighter.reserveTargets, [4, 3, 3]);
      expect(LighterWeek.lighten(_squat()).sideSets, isNull);
      expect(LighterWeek.lighten(_squat()).sets, 2);
    });

    test('w taperze tak samo, a w ostatnich dniach po dwie serie', () {
      expect(Taper.taper(wide).sideSets, SideSets(left: 2, right: 3));
      expect(Taper.light(wide).sideSets, isNull);
      expect(Taper.light(wide).sets, 2);
    });

    test('po przerwie odpada około jednej trzeciej', () {
      final trimmed = Comeback.trimExercise(wide);
      expect(trimmed.sideSets, SideSets(left: 2, right: 3));
      expect(trimmed.reserveTargets, [2, 2, 2]);
    });
  });

  group('zmiana w kolejnym tygodniu', () {
    test('może dołożyć serię jednej stronie', () {
      final exercise = _squat(
        changes: [
          WeekChange(fromWeek: 3, sideSets: SideSets(left: 2, right: 4)),
          WeekChange(fromWeek: 5, sets: 3),
        ],
      );
      expect(exercise.inWeek(2).sideSets, SideSets(left: 2, right: 3));
      expect(exercise.inWeek(3).sideSets, SideSets(left: 2, right: 4));
      expect(exercise.inWeek(5).sideSets, isNull);
      expect(exercise.inWeek(5).sets, 3);
    });

    test('opisuje obie strony i zna serie każdej', () {
      final change = WeekChange(
        fromWeek: 3,
        sideSets: SideSets(left: 2, right: 4),
        range: IntRange(4, 6),
      );
      expect(change.describe(), 'serie P: 4, L: 2, 4–6 powt.');
      expect(change.setsOn(Side.left), 2);
      expect(change.sets, 4);
      expect(change.startingAt(4).sideSets, change.sideSets);
      expect(change.withoutAmount()!.sideSets, change.sideSets);
      expect(change.withoutSides().sideSets, isNull);
      expect(change.withoutSides().sets, 4);
      expect(change.withoutSides().range, change.range);
    });
  });

  group('zapis', () {
    final exercise = _squat(
      changes: [WeekChange(fromWeek: 2, sideSets: SideSets(left: 3, right: 4))],
    );

    test('wraca z planu i z historii bez zmian', () {
      final read = exerciseFromFields(JsonFields.of(exerciseToJson(exercise)));
      expect(read.sideSets, exercise.sideSets);
      expect(read.changes.single.sideSets, SideSets(left: 3, right: 4));

      final workout = _done(_squat(), [for (final side in _order) _set(side)]);
      final restored = completedWorkoutFromJson(
        completedWorkoutToJson(workout),
      );
      expect(restored.logs.single.setNumber(4), 3);
    });

    test('w kodzie wymaga aplikacji 0.3.7', () {
      expect(codeVersionFor(exercise), 3);
      expect(codeVersionFor(exercise.copyWith(changes: const [])), 3);
      final equal = exercise.copyWith(sets: 3);
      expect(codeVersionFor(equal), 3, reason: 'strony różnią się od tyg. 2');
      expect(codeVersionFor(equal.copyWith(changes: const [])), 1);
    });
  });
}
