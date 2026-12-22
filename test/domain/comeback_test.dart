import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/comeback.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/set_result.dart';
import 'package:planer_treningow/domain/workout.dart';

final _return = DateTime(2026, 12, 21, 18);

DateTime _day(int days, {int hour = 18}) =>
    DateTime(_return.year, _return.month, _return.day + days, hour);

/// Powrót 21 grudnia po [days] dniach przerwy, widziany w dniu [today].
/// [later] to dni treningów już po powrocie.
Comeback _after(int days, {int today = 0, List<int> later = const []}) =>
    Comeback.latest([
      _day(-days - 2),
      _day(-days),
      if (today > 0) _day(0),
      for (final day in later) _day(day),
    ], _day(today))!;

/// Ulga w procentach w kolejnych tygodniach od powrotu.
List<double> _weekly(Comeback comeback, int weeks) => [
  for (var week = 0; week < weeks; week++)
    (comeback.reductionAt(_day(week * 7)) * 1000).round() / 10,
];

SetResult _set(double? kg) =>
    SetResult(measure: Measure.reps, value: 8, weightKg: kg);

void main() {
  test('bez przerwy nie ma powrotu', () {
    expect(Comeback.latest([], _return), isNull);
    expect(Comeback.latest([_day(-7), _day(-3)], _return), isNull);
  });

  test('17,5% schodzi przez 4 tygodnie, a w piątym są pełne ciężary', () {
    final comeback = _after(43);
    expect(_weekly(comeback, 6), [17.5, 12.5, 7.5, 2.5, 0, 0]);
    expect(comeback.weeks, 4);
  });

  test('liczba tygodni zależy od długości przerwy', () {
    expect(_weekly(_after(8), 2), [5, 0]);
    expect(_weekly(_after(15), 3), [7.5, 2.5, 0]);
    expect(_weekly(_after(22), 3), [10, 5, 0]);
    expect(_weekly(_after(365), 7), [30, 25, 20, 15, 10, 5, 0]);
    expect(_after(8).weeks, 1);
    expect(_after(22).weeks, 2);
    expect(_after(365).weeks, 6);
  });

  test('tydzień zmienia się co 7 dni od pierwszego treningu', () {
    for (final (day, week) in [(0, 1), (6, 1), (7, 2), (13, 2), (14, 3)]) {
      expect(_after(43).weekAt(_day(day, hour: 6)), week, reason: 'dzień $day');
    }
  });

  test('trening w tygodniu ulgi nie zaczyna jej od nowa', () {
    final comeback = _after(43, today: 9, later: [2, 4, 7]);
    expect(comeback.since, _day(0));
    expect(comeback.reductionAt(_day(9)), closeTo(0.125, 1e-9));
  });

  group('nowa przerwa w trakcie ulgi', () {
    test('tydzień opuszczony to ten sam poziom', () {
      // Po tygodniu z −17,5% zostało 12,5%, a przerwa dokłada 5%.
      final comeback = _after(43, today: 12, later: [4]);
      expect(comeback.since, _day(12));
      expect(comeback.pause.days, 8);
      expect(comeback.startReduction, closeTo(0.175, 1e-9));
    });

    test('dłuższa przerwa dokłada więcej, ale razem najwyżej 30%', () {
      expect(
        _after(43, today: 26, later: [4]).startReduction,
        closeTo(0.225, 1e-9),
      );
      expect(_after(43, today: 200, later: [4]).startReduction, 0.30);
    });

    test('po zakończeniu ulgi liczy się sama', () {
      final comeback = _after(8, today: 28, later: [3, 7, 14, 20]);
      expect(comeback.startReduction, closeTo(0.05, 1e-9));
    });

    test('trening co 8 dni nie schodzi coraz niżej', () {
      final comeback = _after(8, today: 40, later: [8, 16, 24, 32]);
      expect(comeback.startReduction, closeTo(0.05, 1e-9));
    });
  });

  test('opis mówi, który to tydzień', () {
    expect(_after(10).describe(_day(0)), '−5% po 10 dniach przerwy');
    expect(
      _after(43).describe(_day(8)),
      '−12,5% po 43 dniach przerwy (tydzień 2 z 4)',
    );
  });

  test('plan kolejnych tygodni w słowach', () {
    expect(_after(8).plan, 'Za 7 dni wracasz do pełnych ciężarów.');
    expect(_after(15).plan, 'Za 7 dni −2,5%, a w 3. tygodniu pełne ciężary.');
    expect(
      _after(36).plan,
      'Za 7 dni −10%, potem −5%, a w 4. tygodniu pełne ciężary.',
    );
    expect(
      _after(43).plan,
      'Za 7 dni −12,5%, potem −7,5% i −2,5%, a w 5. tygodniu pełne ciężary.',
    );
  });

  group('mniej serii', () {
    test('tylko w pierwszym tygodniu po przerwie od 2 tygodni', () {
      expect(_after(14).hasFewerSetsAt(_day(0)), isFalse);
      expect(_after(15).hasFewerSetsAt(_day(0)), isTrue);
      expect(_after(15).hasFewerSetsAt(_day(6)), isTrue);
      expect(_after(15).hasFewerSetsAt(_day(7)), isFalse);
    });

    test('ok. 1/3 mniej, najmniej 2', () {
      expect(
        [for (var sets = 1; sets <= 8; sets++) Comeback.setsFor(sets)],
        [1, 2, 2, 3, 3, 4, 5, 5],
      );
    });

    test('odpadają ostatnie serie razem z ich RIR i AMRAP', () {
      final trimmed = Comeback.trimExercise(
        StrengthExercise(
          name: 'Squat',
          reps: IntRange(6, 8),
          sets: 4,
          reserveTargets: const [3, 2, 1, 0],
          amrapSets: const {3},
        ),
      );
      expect(trimmed.sets, 3);
      expect(trimmed.reserveTargets, [3, 2, 1]);
      expect(trimmed.amrapSets, isEmpty);
    });

    test('superseria dalej jest poprawna, a rozgrzewka bez zmian', () {
      for (var sets = 2; sets <= 8; sets++) {
        Exercise exercise(String name, int sets) => StrengthExercise(
          name: name,
          reps: IntRange(6, 8),
          sets: sets,
          group: 'A',
        );
        final trimmed = Comeback.trim(
          Workout(
            name: 'W',
            warmUp: [exercise('Rozgrzewka', 3).withGroup(null)],
            mainExercises: [exercise('Push', sets), exercise('Pull', sets - 1)],
          ),
        );
        final main = trimmed.exercisesIn(WorkoutPhase.main);
        expect(main.map((exercise) => exercise.name), ['Push', 'Pull']);
        expect(trimmed.exercisesIn(WorkoutPhase.warmUp).single.sets, 3);
      }
    });
  });

  group('ulga w ćwiczeniu', () {
    const relief = Relief(reduction: 0.1, fullWeightKg: 100);

    test('lżejsze serie liczą się jako ulga', () {
      expect(relief.wasTaken([_set(90), _set(97.5)]), isTrue);
    });

    test('pełny ciężar kończy ulgę', () {
      expect(relief.wasTaken([_set(90), _set(100)]), isFalse);
    });

    test('samej masy ciała nie da się zmniejszyć', () {
      const bodyweight = Relief(reduction: 0.1, fullWeightKg: 0);
      expect(bodyweight.wasTaken([_set(0), _set(null)]), isTrue);
      expect(bodyweight.wasTaken([_set(5)]), isFalse);
    });
  });
}
