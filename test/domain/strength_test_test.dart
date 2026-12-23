import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/strength_test.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/domain/training_plan.dart';

final _testDate = DateTime(2027, 2, 15);

TestDay _test({TaperMode taper = TaperMode.days7}) => TestDay(
  date: _testDate,
  taper: taper,
  exercises: [TestedExercise(name: 'Back Squat', kind: TestKind.oneRepMax)],
);

DateTime _daysBefore(int days) => DateTime(2027, 2, 15 - days, 18, 30);

void main() {
  group('ciężar AMRAP', () {
    test('w kilogramach albo procentach 1RM', () {
      expect(TestLoad.parse('80'), const TestLoad.kilograms(80));
      expect(TestLoad.parse('82,5 kg'), const TestLoad.kilograms(82.5));
      expect(TestLoad.parse('75%'), const TestLoad.percent(75));
      expect(const TestLoad.percent(75).label, '75% 1RM');
      expect(const TestLoad.kilograms(82.5).text, '82,5');
    });

    test('ciężar całkowity liczy masę ciała albo procent szacunku', () {
      expect(
        const TestLoad.kilograms(20).totalKg(oneRepMaxKg: 140, bodyKg: 80),
        100,
      );
      expect(const TestLoad.percent(75).totalKg(oneRepMaxKg: 120), 90);
    });

    for (final text in ['', 'dużo', '0', '120%', '-5']) {
      test('odrzuca „$text”', () {
        expect(() => TestLoad.parse(text), throwsA(isA<ValidationException>()));
      });
    }
  });

  group('ćwiczenie w teście', () {
    test('ma czytelny opis', () {
      expect(TestedExercise(name: 'A', kind: TestKind.oneRepMax).label, '1RM');
      expect(
        TestedExercise(name: 'A', kind: TestKind.repMax, reps: 3).label,
        '3RM',
      );
      expect(
        TestedExercise(name: 'A', kind: TestKind.maxReps).label,
        'maks. powtórzeń',
      );
      expect(
        TestedExercise(
          name: 'A',
          kind: TestKind.amrap,
          load: const TestLoad.kilograms(60),
        ).label,
        'AMRAP 60 kg',
      );
    });

    test('1RM zawsze na 1 powtórzenie, xRM od 2 do 12', () {
      expect(
        TestedExercise(name: 'A', kind: TestKind.oneRepMax, reps: 5).reps,
        1,
      );
      expect(
        () => TestedExercise(name: 'A', kind: TestKind.repMax, reps: 1),
        throwsA(isA<ValidationException>()),
      );
      expect(
        () => TestedExercise(name: 'A', kind: TestKind.amrap),
        throwsA(isA<ValidationException>()),
      );
    });
  });

  group('dzień testu', () {
    test('pamięta sam dzień i liczy dni do testu', () {
      final test = TestDay(
        date: DateTime(2027, 2, 15, 9, 30),
        exercises: [TestedExercise(name: 'A', kind: TestKind.oneRepMax)],
      );
      expect(test.date, DateTime(2027, 2, 15));
      expect(test.daysUntil(_daysBefore(12)), 12);
      expect(test.daysUntil(DateTime(2027, 2, 16)), -1);
    });

    test('fazy taperu 7-dniowego', () {
      final test = _test();
      expect(test.phaseAt(_daysBefore(8)), isNull);
      expect(test.phaseAt(_daysBefore(7)), TaperPhase.taper);
      expect(test.phaseAt(_daysBefore(3)), TaperPhase.taper);
      expect(test.phaseAt(_daysBefore(2)), TaperPhase.finalDays);
      expect(test.phaseAt(_daysBefore(1)), TaperPhase.finalDays);
      expect(test.phaseAt(_daysBefore(0)), TaperPhase.testDay);
      expect(test.phaseAt(_daysBefore(-1)), isNull);
      expect(test.taperStart, DateTime(2027, 2, 8));
    });

    test('taper 14-dniowy zaczyna się tydzień wcześniej', () {
      final test = _test(taper: TaperMode.days14);
      expect(test.phaseAt(_daysBefore(14)), TaperPhase.taper);
      expect(test.phaseAt(_daysBefore(15)), isNull);
    });

    test('przy własnym taperze aplikacja zna tylko dzień testu', () {
      final test = _test(taper: TaperMode.own);
      expect(test.phaseAt(_daysBefore(3)), isNull);
      expect(test.phaseAt(_daysBefore(1)), isNull);
      expect(test.phaseAt(_daysBefore(0)), TaperPhase.testDay);
      expect(test.taperStart, isNull);
    });

    test('ćwiczenie nie może się powtórzyć, a test nie może być pusty', () {
      expect(
        () => TestDay(date: _testDate, exercises: const []),
        throwsA(isA<ValidationException>()),
      );
      expect(
        () => TestDay(
          date: _testDate,
          exercises: [
            TestedExercise(name: 'Squat', kind: TestKind.oneRepMax),
            TestedExercise(name: ' squat ', kind: TestKind.repMax, reps: 3),
          ],
        ),
        throwsA(isA<ValidationException>()),
      );
    });
  });

  group('plan z datami testu', () {
    final squat = StrengthExercise(
      name: 'Back Squat',
      reps: IntRange(5, 5),
      sets: 3,
      tracksWeight: true,
    );
    final plan = TrainingPlan(
      id: 'plan',
      name: 'Plan',
      workouts: [
        Workout(name: 'A', mainExercises: [squat]),
      ],
      fixedTests: [
        TestDay(
          date: DateTime(2027, 3, 20),
          exercises: [
            TestedExercise(name: 'Back Squat', kind: TestKind.oneRepMax),
          ],
        ),
        _test(),
      ],
    );

    test('układa testy od najwcześniejszego i wybiera najbliższy', () {
      expect(plan.tests.first.date, _testDate);
      expect(plan.nextTestAt(_daysBefore(3))!.date, _testDate);
      expect(
        plan.nextTestAt(DateTime(2027, 2, 16))!.date,
        DateTime(2027, 3, 20),
      );
      expect(plan.nextTestAt(DateTime(2027, 4)), isNull);
      expect(plan.taperPhaseAt(_daysBefore(3)), TaperPhase.taper);
    });

    test('znajduje ćwiczenie planu po nazwie', () {
      expect(plan.strengthExerciseNamed(' back squat'), squat);
      expect(plan.strengthExerciseNamed('Back   Squat'), squat);
      expect(plan.strengthExerciseNamed('Bench'), isNull);
    });

    test('kopie zachowują daty testu', () {
      expect(plan.copyWith(name: 'B').tests, hasLength(2));
      expect(plan.ownCopy(id: 'kopia', name: 'Kopia').tests, hasLength(2));
    });
  });
}
