import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/progress.dart';
import 'package:planer_treningow/domain/progression.dart';
import 'package:planer_treningow/domain/set_result.dart';
import 'package:planer_treningow/domain/strength_model.dart';

const _advisor = ProgressionAdvisor(ClassicModel());
final _today = DateTime(2026, 12, 21, 18);

StrengthExercise _exercise({
  String name = 'Back Squat',
  IntRange? reps,
  int sets = 3,
  List<int> reserve = const [2],
  bool tracksWeight = true,
  bool usesBodyweight = false,
  double weightStepKg = 2.5,
  ProgressionMode progression = ProgressionMode.auto,
}) => StrengthExercise(
  name: name,
  reps: reps ?? IntRange(8, 10),
  sets: sets,
  reserveTargets: reserve,
  tracksWeight: tracksWeight,
  usesBodyweight: usesBodyweight,
  weightStepKg: weightStepKg,
  progression: progression,
);

SetResult _set(int reps, double? kg, int? rir) =>
    SetResult(measure: Measure.reps, value: reps, weightKg: kg, reserve: rir);

/// Trening [daysAgo] dni temu z seriami [sets] (powtórzenia, ciężar, RIR).
CompletedWorkout _done(
  int daysAgo,
  Exercise planned,
  List<(int, double?, int?)> sets, {
  double? bodyWeightKg,
}) {
  final day = _today.subtract(Duration(days: daysAgo));
  return CompletedWorkout(
    workoutName: 'Nogi',
    startedAt: day,
    finishedAt: day.add(const Duration(hours: 1)),
    bodyWeightKg: bodyWeightKg,
    logs: [
      ExerciseLog(
        exerciseName: planned.name,
        exercise: planned,
        results: [for (final (reps, kg, rir) in sets) _set(reps, kg, rir)],
      ),
    ],
  );
}

PreviousPerformance? _previous(
  Exercise exercise,
  List<CompletedWorkout> workouts, {
  ProgressionAdvisor advisor = _advisor,
}) => advisor.previousFor(TrainingHistory(workouts), exercise, today: _today);

void main() {
  group('tryb progresji', () {
    test('automatyczny zależy od szerokości zakresu i RIR w planie', () {
      expect(
        _exercise().effectiveProgression,
        ProgressionMode.doubleProgression,
      );
      expect(
        _exercise(reps: IntRange(5, 5)).effectiveProgression,
        ProgressionMode.loadToReserve,
      );
      expect(
        _exercise(reps: IntRange(5, 6)).effectiveProgression,
        ProgressionMode.loadToReserve,
      );
      expect(
        _exercise(reps: IntRange(5, 5), reserve: []).effectiveProgression,
        ProgressionMode.doubleProgression,
      );
    });

    test('wybór z kreatora wygrywa z automatycznym', () {
      expect(
        _exercise(
          reps: IntRange(5, 5),
          progression: ProgressionMode.doubleProgression,
        ).effectiveProgression,
        ProgressionMode.doubleProgression,
      );
      expect(
        _exercise(progression: ProgressionMode.loadToReserve)
            .effectiveProgression,
        ProgressionMode.loadToReserve,
      );
    });
  });

  group('podwójna progresja', () {
    final squat = _exercise();

    test('wszystkie serie na górze zakresu: +1 skok', () {
      final previous = _previous(squat, [
        _done(7, squat, [(10, 100, 2), (10, 100, 2), (10, 100, 2)]),
      ])!;

      expect(previous.advice!.kind, AdviceKind.increase);
      expect(previous.suggestedWeight(0), 102.5);
      expect(
        previous.advice!.note,
        '+2,5 kg: poprzednio wszystkie serie na górze zakresu',
      );
    });

    test('przy dużym zapasie: +2 skoki', () {
      final previous = _previous(squat, [
        _done(7, squat, [(10, 100, 5), (10, 100, 5), (10, 100, 5)]),
      ])!;

      // Epley: 1RM = 150, a przy 105 kg wychodzi 12,9 ≥ 10 + RIR 2.
      expect(previous.suggestedWeight(0), 105);
      expect(previous.advice!.note, contains('z dużym zapasem'));
    });

    test('za duży skok na zakres: ten sam ciężar i więcej powtórzeń', () {
      final raise = _exercise(name: 'Lateral Raise', reps: IntRange(12, 15));
      final previous = _previous(raise, [
        _done(7, raise, [(15, 10, 2), (15, 10, 2), (15, 10, 2)]),
      ])!;

      expect(previous.advice!.kind, AdviceKind.addReps);
      expect(previous.suggestedWeight(0), 10);
      expect(
        previous.advice!.note,
        'Zostań przy ciężarze: +2,5 kg to za duży skok na ten zakres',
      );
    });

    test('poniżej góry zakresu: ten sam ciężar, o powtórzenie więcej', () {
      final previous = _previous(squat, [
        _done(7, squat, [(9, 100, 2), (9, 100, 2), (8, 100, 1)]),
      ])!;

      final advice = previous.advice!;
      expect(advice.kind, AdviceKind.addReps);
      expect(advice.note, isNull);
      expect(previous.suggestedWeight(2), 100);
      expect(advice.repTarget(9), 10);
      expect(advice.repTarget(8), 9);
      expect(advice.repTarget(10), 10);
    });

    test('dwa treningi z rzędu poniżej dolnej granicy: −1 skok', () {
      final previous = _previous(squat, [
        _done(3, squat, [(8, 100, 2), (7, 100, 1), (6, 100, 0)]),
        _done(7, squat, [(8, 100, 2), (7, 100, 0), (7, 100, 0)]),
      ])!;

      expect(previous.advice!.kind, AdviceKind.decrease);
      expect(previous.suggestedWeight(0), 97.5);
    });

    test('jeden słabszy trening nie obniża ciężaru', () {
      final previous = _previous(squat, [
        _done(3, squat, [(8, 100, 2), (7, 100, 1), (6, 100, 0)]),
        _done(7, squat, [(9, 100, 2), (9, 100, 2), (8, 100, 2)]),
      ])!;

      expect(previous.advice!.kind, AdviceKind.addReps);
    });

    test(
      'poniżej zakresu przy większym zapasie niż w planie to nie spadek',
      () {
        final previous = _previous(squat, [
          _done(3, squat, [(7, 100, 4), (7, 100, 4), (7, 100, 4)]),
          _done(7, squat, [(7, 100, 4), (7, 100, 4), (7, 100, 4)]),
        ])!;

        expect(previous.advice!.kind, AdviceKind.addReps);
      },
    );
  });

  group('ciężar do RIR', () {
    test('ciężar z szacunku 1RM, zaokrąglony w dół do skoku', () {
      final heavy = _exercise(reps: IntRange(5, 5));
      final previous = _previous(heavy, [
        _done(7, heavy, [(5, 100, 3), (5, 100, 3), (5, 100, 3)]),
      ])!;

      // 1RM = 100 × (1 + 8/30) = 126,7; na 5 powt. przy RIR 2: 102,7 kg.
      expect(previous.advice!.kind, AdviceKind.load);
      expect(previous.suggestedWeight(0), 102.5);
      expect(previous.suggestedWeight(2), 102.5);
      expect(
        previous.advice!.note,
        '102,5 kg z szacunku 1RM: 5 powt. przy RIR 2',
      );
    });

    test('działa także po zmianie zapisu serii', () {
      final heavy = _exercise(reps: IntRange(5, 5));
      final before = _exercise();
      final previous = _previous(heavy, [
        _done(7, before, [(10, 100, 2), (10, 100, 2), (10, 100, 2)]),
      ])!;

      expect(previous.isComparable, isFalse);
      // 1RM = 140; na 5 powt. przy RIR 2: 113,5 kg.
      expect(previous.suggestedWeight(0), 112.5);
    });

    test('z masą ciała podaje samo obciążenie', () {
      final pullUp = _exercise(
        name: 'Pull-up',
        reps: IntRange(5, 5),
        usesBodyweight: true,
        weightStepKg: 1.25,
      );
      final previous = _previous(pullUp, [
        _done(7, pullUp, [(5, 10, 3)], bodyWeightKg: 80),
      ])!;

      // 1RM = 90 × (1 + 8/30) = 114; na 5 przy RIR 2: 92,4 kg, czyli 12,4 kg
      // obciążenia, w dół do 1,25 kg: 11,25.
      expect(previous.suggestedWeight(0), 11.25);
    });

    test('poniżej masy ciała podpowiada samą masę ciała', () {
      final dip = _exercise(
        name: 'Dip',
        reps: IntRange(5, 5),
        usesBodyweight: true,
        weightStepKg: 1.25,
      );
      final previous = _previous(dip, [
        _done(7, dip, [(5, 0, 0)], bodyWeightKg: 80),
      ])!;

      expect(previous.suggestedWeight(0), 0);
      expect(previous.advice!.note, startsWith('Masa ciała z szacunku 1RM'));
    });

    test('bez znanej masy ciała wraca do podwójnej progresji', () {
      final pullUp = _exercise(
        name: 'Pull-up',
        reps: IntRange(5, 5),
        usesBodyweight: true,
      );
      final previous = _previous(pullUp, [
        _done(7, pullUp, [(5, 10, 2), (5, 10, 2), (5, 10, 2)]),
      ])!;

      expect(previous.advice!.kind, AdviceKind.increase);
      expect(previous.suggestedWeight(0), 12.5);
    });

    test('model eksperymentalny też daje ciężar', () {
      final heavy = _exercise(reps: IntRange(5, 5));
      final previous = _previous(heavy, [
        _done(7, heavy, [(5, 100, 2), (5, 100, 2), (5, 100, 2)]),
      ], advisor: const ProgressionAdvisor(ExperimentalModel()))!;

      expect(previous.advice!.kind, AdviceKind.load);
      expect(previous.suggestedWeight(0), isNotNull);
    });
  });

  test('ćwiczenie bez ciężaru nie dostaje podpowiedzi', () {
    final plank = _exercise(name: 'Push-up', tracksWeight: false);
    final previous = _previous(plank, [
      _done(7, plank, [(10, null, 2), (10, null, 2), (10, null, 2)]),
    ])!;

    expect(previous.advice, isNull);
  });

  test('bez historii nie ma podpowiedzi', () {
    expect(_previous(_exercise(), const []), isNull);
  });
}
