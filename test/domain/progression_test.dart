import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/lighter_week.dart';
import 'package:planer_treningow/domain/progress.dart';
import 'package:planer_treningow/domain/progression.dart';
import 'package:planer_treningow/domain/set_result.dart';
import 'package:planer_treningow/domain/strength_model.dart';
import 'package:planer_treningow/domain/workout_variant.dart';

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
  WorkoutVariant? variant,
  double? relief,
}) {
  final day = _today.subtract(Duration(days: daysAgo));
  return CompletedWorkout(
    workoutName: 'Nogi',
    startedAt: day,
    finishedAt: day.add(const Duration(hours: 1)),
    bodyWeightKg: bodyWeightKg,
    variant: variant,
    logs: [
      ExerciseLog(
        exerciseName: planned.name,
        exercise: planned,
        relief: relief,
        results: [for (final (reps, kg, rir) in sets) _set(reps, kg, rir)],
      ),
    ],
  );
}

PreviousPerformance? _previous(
  Exercise exercise,
  List<CompletedWorkout> workouts, {
  ProgressionAdvisor advisor = _advisor,
  WorkoutVariant? variant,
}) => advisor.previousFor(
  TrainingHistory(workouts),
  exercise,
  today: _today,
  variant: variant,
);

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

  test('więcej serii niż ostatnio nie zatrzymuje progresji', () {
    // Tygodnie 1–2 mają 2 serie, od tygodnia 3 są 3 z innym RIR.
    final before = _exercise(sets: 2, reserve: const [2, 1]);
    final previous = _previous(_exercise(reserve: const [2, 2, 1]), [
      _done(7, before, [(10, 100, 2), (10, 100, 1)]),
    ])!;
    expect(previous.advice!.kind, AdviceKind.increase);
    expect(previous.suggestedWeight(2), 102.5);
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

  group('powrót po przerwie', () {
    test('po 10 dniach ciężary o 5% niżej, te same powtórzenia', () {
      final squat = _exercise();
      final previous = _previous(squat, [
        _done(10, squat, [(9, 100, 2), (9, 100, 2), (8, 102.5, 2)]),
      ])!;

      expect(previous.advice!.kind, AdviceKind.comeback);
      expect(previous.advice!.note, contains('−5% po 10 dniach przerwy'));
      expect(previous.suggestedWeight(0), 95);
      // 102,5 × 0,95 = 97,375, w dół do skoku.
      expect(previous.suggestedWeight(2), 95);
      expect(previous.advice!.note, endsWith('te same powtórzenia'));
      expect(previous.advice!.repTarget(9), isNull);
    });

    test('po trzech tygodniach przerwy 10%', () {
      final squat = _exercise();
      final previous = _previous(squat, [
        _done(23, squat, [(9, 100, 2), (9, 100, 2), (9, 100, 2)]),
      ])!;

      expect(previous.advice!.note, contains('−10%'));
      expect(previous.suggestedWeight(0), 90);
    });

    test('przerwę liczy od ostatniego treningu w ogóle', () {
      final squat = _exercise();
      final bench = _exercise(name: 'Bench Press');
      final previous = _previous(squat, [
        _done(12, squat, [(10, 100, 2), (10, 100, 2), (10, 100, 2)]),
        _done(6, bench, [(8, 70, 2), (8, 70, 2), (8, 70, 2)]),
      ])!;

      expect(previous.advice!.kind, AdviceKind.increase);
    });

    test('ulga obejmuje wszystkie treningi tygodnia, np. górę i dół', () {
      final squat = _exercise();
      final bench = _exercise(name: 'Bench Press');
      // Powrót 3 dni temu od wyciskania, a przysiad jest dopiero dziś.
      final previous = _previous(squat, [
        _done(24, squat, [(10, 100, 2), (10, 100, 2), (10, 100, 2)]),
        _done(3, bench, [(8, 65, 4)], relief: 0.075),
      ])!;

      expect(previous.advice!.note, contains('−7,5% po 21 dniach'));
      expect(previous.suggestedWeight(0), 92.5);
    });

    group('w kolejnych tygodniach', () {
      final squat = _exercise();
      const before = [(10, 100.0, 2), (10, 100.0, 2), (10, 100.0, 2)];

      /// Powrót [daysAgo] dni temu po 43 dniach przerwy, czyli z ulgą 17,5%.
      List<CompletedWorkout> returned(int daysAgo) => [
        _done(daysAgo + 43, squat, before),
        _done(daysAgo, squat, [(10, 82.5, 4)], relief: 0.175),
        if (daysAgo > 7)
          _done(daysAgo - 7, squat, [(10, 87.5, 4)], relief: 0.125),
        if (daysAgo > 14)
          _done(daysAgo - 14, squat, [(10, 92.5, 4)], relief: 0.075),
        if (daysAgo > 21)
          _done(daysAgo - 21, squat, [(10, 97.5, 3)], relief: 0.025),
      ];

      test('procent liczy się od ciężarów sprzed przerwy', () {
        for (final (daysAgo, weight, percent) in [
          (3, 82.5, '−17,5%'),
          (7, 87.5, '−12,5%'),
          (14, 92.5, '−7,5%'),
          (21, 97.5, '−2,5%'),
        ]) {
          final previous = _previous(squat, returned(daysAgo))!;
          expect(previous.suggestedWeight(0), weight, reason: percent);
          expect(previous.advice!.note, startsWith(percent));
          expect(previous.advice!.relief, isNotNull);
          expect(previous.date, _today.subtract(Duration(days: daysAgo + 43)));
        }
      });

      test('po uldze najpierw pełne ciężary, a potem progresja', () {
        final first = _previous(squat, returned(28))!;
        expect(first.suggestedWeight(0), 100);
        expect(first.advice!.relief, isNull);
        expect(first.advice!.note, contains('jak przed przerwą'));

        final next = _previous(squat, [
          ...returned(31),
          _done(3, squat, before),
        ])!;
        expect(next.advice!.kind, AdviceKind.increase);
        expect(next.suggestedWeight(0), 102.5);
      });

      test('pełny ciężar wzięty mimo ulgi kończy ją w tym ćwiczeniu', () {
        final previous = _previous(squat, [
          _done(50, squat, before),
          _done(7, squat, before),
        ])!;
        expect(previous.advice!.kind, AdviceKind.increase);
      });

      test('ćwiczenie zaczęte po powrocie idzie zwykłą progresją', () {
        final press = _exercise(name: 'Leg Press');
        final previous = _previous(press, [
          ...returned(7),
          _done(4, press, before),
        ])!;
        expect(previous.advice!.kind, AdviceKind.increase);
      });

      test('ciężar do RIR liczy się z 1RM sprzed przerwy', () {
        final heavy = _exercise(reps: IntRange(5, 5));
        List<CompletedWorkout> history(int daysAgo, int reported) => [
          _done(daysAgo + 43, heavy, [(5, 100, 2)]),
          for (var day = daysAgo; day > 0; day -= 7)
            _done(day, heavy, [(5, 80, reported)], relief: 0.175),
        ];
        final full = _previous(heavy, [
          _done(3, heavy, [(5, 100, 2)]),
        ])!.suggestedWeight(0)!;
        // RIR wpisany w tygodniu z ulgą niczego nie zmienia.
        for (final reported in [2, 4]) {
          final second = _previous(heavy, history(7, reported))!;
          expect(second.suggestedWeight(0), full * 0.875);
          expect(second.advice!.note, contains('−12,5% po 43 dniach'));
          final last = _previous(heavy, history(28, reported))!;
          expect(last.suggestedWeight(0), full);
          expect(last.advice!.relief, isNull);
        }
      });

      test('mniej serii w pierwszym tygodniu nie zrywa porównania', () {
        final shorter = _exercise(sets: 2);
        final previous = _previous(shorter, [_done(43, squat, before)])!;
        expect(previous.isComparable, isTrue);
        expect(previous.suggestedWeight(1), 82.5);
        expect(
          previous.advice!.note,
          startsWith('−17,5% i mniej serii po 43 dniach przerwy'),
        );
        // Plan z mniejszą liczbą serii to nie skutek przerwy.
        final second = _previous(shorter, returned(7))!;
        expect(second.isComparable, isTrue);
        expect(second.advice!.note, startsWith('−12,5% po 43 dniach przerwy'));
      });

      test('taper i lżejszy tydzień po przerwie też mają ulgę', () {
        for (final variant in [WorkoutVariant.taper, WorkoutVariant.lighter]) {
          double suggested(int daysAgo) => _previous(squat, [
            _done(daysAgo, squat, before),
          ], variant: variant)!.suggestedWeight(0)!;
          expect(suggested(22), lessThan(suggested(3)), reason: variant.label);
        }
      });
    });

    test('w ćwiczeniu z masą ciała procent od masy ciała z obciążeniem', () {
      final pullUp = _exercise(
        name: 'Pull-up',
        reps: IntRange(5, 8),
        usesBodyweight: true,
        weightStepKg: 1.25,
      );
      final previous = _previous(pullUp, [
        _done(9, pullUp, [
          (6, 20, 2),
          (6, 20, 2),
          (6, 20, 2),
        ], bodyWeightKg: 80),
      ])!;

      // (80 + 20) × 0,95 − 80 = 15.
      expect(previous.suggestedWeight(0), 15);
    });

    test('ciężar do RIR też jest niższy', () {
      final heavy = _exercise(reps: IntRange(5, 5));
      final normal = _previous(heavy, [
        _done(7, heavy, [(5, 100, 2), (5, 100, 2), (5, 100, 2)]),
      ])!;
      final afterBreak = _previous(heavy, [
        _done(16, heavy, [(5, 100, 2), (5, 100, 2), (5, 100, 2)]),
      ])!;

      expect(afterBreak.advice!.kind, AdviceKind.load);
      expect(afterBreak.advice!.note, contains('po 16 dniach przerwy'));
      expect(
        afterBreak.suggestedWeight(0)!,
        lessThan(normal.suggestedWeight(0)!),
      );
    });
  });

  group('lżejszy tydzień', () {
    test('ciężar z szacunku 1RM na RIR o 2 wyższy', () {
      final squat = _exercise(reserve: const [2, 2, 1]);
      final lighter = LighterWeek.lighten(squat) as StrengthExercise;
      final previous = _previous(lighter, [
        _done(4, squat, [(10, 100, 2), (10, 100, 2), (10, 100, 1)]),
      ], variant: WorkoutVariant.lighter)!;

      expect(previous.advice!.kind, AdviceKind.load);
      expect(previous.advice!.note, startsWith('Lżejszy tydzień:'));
      expect(previous.advice!.note, contains('na 10 powt. przy RIR 4'));
      expect(previous.suggestedWeight(0)!, lessThan(100));
    });

    test('bez szacunku ciężar z ostatniego treningu', () {
      final pullUp = _exercise(name: 'Pull-up', usesBodyweight: true);
      final lighter = LighterWeek.lighten(pullUp) as StrengthExercise;
      final previous = _previous(lighter, [
        _done(4, pullUp, [(8, 10, 2), (8, 10, 2), (8, 10, 2)]),
      ], variant: WorkoutVariant.lighter)!;

      expect(
        previous.advice!.note,
        'Lżejszy tydzień: 10 kg jak ostatnio, RIR 4',
      );
    });
  });

  group('treningi odmienne nie są punktem odniesienia', () {
    // Lżejszy tydzień z 1 i 2 serii robi tyle samo, więc sam zapis serii go
    // nie odróżnia.
    for (final sets in [1, 2, 3]) {
      for (final variant in [WorkoutVariant.lighter, WorkoutVariant.taper]) {
        test('$sets serie po odmianie „${variant.label}”', () {
          final exercise = _exercise(sets: sets);
          final easier = LighterWeek.lighten(exercise);
          final previous = _previous(exercise, [
            _done(9, exercise, [for (var i = 0; i < sets; i++) (9, 60, 2)]),
            _done(2, easier, [
              for (var i = 0; i < easier.sets; i++) (9, 45, 4),
            ], variant: variant),
          ])!;
          expect(previous.isComparable, isTrue);
          expect(previous.resultFor(0)!.weightKg, 60);
          expect(previous.suggestedWeight(0), 60);
        });
      }
    }

    test('sam lżejszy tydzień w historii nie daje podpowiedzi', () {
      final exercise = _exercise(sets: 1);
      final previous = _previous(exercise, [
        _done(2, exercise, [(9, 45, 4)], variant: WorkoutVariant.lighter),
      ])!;
      expect(previous.isComparable, isFalse);
      expect(previous.suggestedWeight(0), isNull);
    });

    test('test porównuje się z testem, a nie ze zwykłym treningiem', () {
      final attempts = _exercise(reps: IntRange.exactly(1));
      final history = TrainingHistory([
        _done(60, attempts, [
          (1, 100, 2),
          (1, 105, 1),
          (1, 110, 0),
        ], variant: WorkoutVariant.test),
        _done(3, _exercise(), [(9, 80, 2)]),
      ]);
      final previous = history.previousFor(attempts, isTest: true)!;
      expect(previous.resultFor(2)!.weightKg, 110);
      expect(history.previousFor(attempts)!.isComparable, isFalse);
    });
  });

  test('podpowiedź nie ma ogona z rachunku na ułamkach', () {
    final exercise = _exercise(weightStepKg: 0.2);
    final previous = _previous(exercise, [
      _done(3, exercise, [(10, 10.1, 2), (10, 10.1, 2), (10, 10.1, 2)]),
    ])!;
    final weight = previous.suggestedWeight(0)!;
    expect(weight, (weight * 1000).round() / 1000);
  });
}
