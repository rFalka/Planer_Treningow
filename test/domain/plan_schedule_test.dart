import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/idle_weeks.dart';
import 'package:planer_treningow/domain/plan_block.dart';
import 'package:planer_treningow/domain/plan_schedule.dart';
import 'package:planer_treningow/domain/training_plan.dart';
import 'package:planer_treningow/domain/training_week.dart';
import 'package:planer_treningow/domain/week_agenda.dart';

import '../client_results.dart';

/// Tydzień z dniem grudnia 2026; 7, 14, 21 i 28 to poniedziałki.
TrainingWeek _week(int day) => TrainingWeek.of(DateTime(2026, 12, day));

DateTime _day(int day, [int hour = 18]) => DateTime(2026, 12, day, hour);

void main() {
  group('kalendarz planu', () {
    final schedule = PlanSchedule(start: _week(7));

    test('liczy tygodnie od startu', () {
      expect(schedule.numberIn(_week(1)), 0);
      expect(schedule.numberIn(_week(13)), 1);
      expect(schedule.numberIn(_week(28)), 4);
      expect(schedule.weekOf(1), _week(7));
      expect(schedule.weekOf(4), _week(28));
    });

    test('powtórzony tydzień przesuwa resztę planu', () {
      final repeated = schedule.withRepeated([_week(14)]);
      expect([7, 14, 21, 28].map((day) => repeated.numberIn(_week(day))), [
        1,
        2,
        2,
        3,
      ]);
      // Tydzień 2 planu to ten, w którym się ćwiczy, a nie opuszczony.
      expect(repeated.weekOf(1), _week(7));
      expect(repeated.weekOf(2), _week(21));
      expect(repeated.weekOf(3), _week(28));
      expect(repeated.repeated, {_week(14)});
      expect(repeated, isNot(schedule));
      expect(repeated, schedule.withRepeated([_week(14)]));
      // Tydzień sprzed startu niczego już nie przesuwa.
      final later = PlanSchedule(start: _week(14), repeated: [_week(7)]);
      expect(later.numberIn(_week(14)), 1);
    });

    test('kto podaje dawniejszy początek, nie jest pytany o minione', () {
      final plan = _planned().startingIn(_week(7), now: _day(23));
      expect(plan.schedule!.passed, {_week(7), _week(14)});
      expect(plan.weekAt(_day(23))!.number, 3);
      expect(IdleWeeks.of(plan, const [], _day(23)), isNull);
      expect(
        _planned().startingIn(_week(28), now: _day(23)).schedule!.passed,
        isEmpty,
      );
    });
  });

  group('tygodnie bez treningu', () {
    final plan = _planned(schedule: PlanSchedule(start: _week(7)));
    CompletedWorkout done(int day) => workoutFrom(plan, 'A', _day(day));

    test('pyta o tygodnie tuż przed bieżącym', () {
      expect(IdleWeeks.of(plan, [done(7)], _day(20)), isNull);
      final one = IdleWeeks.of(plan, [done(7)], _day(21))!;
      expect(one.weeks, [_week(14)]);
      expect((one.first, one.last, one.next), (2, 2, 3));

      final two = IdleWeeks.of(plan, [done(7)], _day(28))!;
      expect(two.weeks, [_week(14), _week(21)]);
      expect((two.first, two.last, two.next), (2, 3, 4));
    });

    test('trening w tym tygodniu to odpowiedź: idziemy dalej', () {
      expect(IdleWeeks.of(plan, [done(7), done(21)], _day(22)), isNull);
      // Trening z innego planu niczego nie mówi.
      final other = workoutFrom(receivedPlan(id: 'inny'), 'A', _day(21));
      expect(IdleWeeks.of(plan, [done(7), other], _day(22)), isNotNull);
    });

    test('powtórzenie wraca do pierwszego opuszczonego tygodnia', () {
      final history = [done(7)];
      final repeated = IdleWeeks.of(plan, history, _day(28))!.repeat();
      expect(repeated.weekAt(_day(28))!.number, 2);
      expect(IdleWeeks.of(repeated, history, _day(29)), isNull);
      // Po następnym tygodniu bez treningu pyta znowu, tylko o niego.
      final later = IdleWeeks.of(repeated, history, DateTime(2027, 1, 4))!;
      expect(later.weeks, [_week(28)]);
      expect((later.first, later.next), (2, 3));
    });

    test('przejście dalej zostawia plan w kalendarzu', () {
      final history = [done(7)];
      final moved = IdleWeeks.of(plan, history, _day(21))!.moveOn();
      expect(moved.weekAt(_day(21))!.number, 3);
      expect(IdleWeeks.of(moved, history, _day(22)), isNull);
    });

    test('po końcu planu pyta tylko o jego tygodnie', () {
      final short = _planned(schedule: PlanSchedule(start: _week(7)), weeks: 2);
      final idle = IdleWeeks.of(short, [done(7)], _day(30))!;
      expect(idle.weeks, [_week(14)]);
      expect(idle.next, isNull);
      expect(idle.moveOn().stageAt(_day(30)), PlanStage.finished);
      // Powtórzenie zaczyna się teraz, a nie w tygodniu tuż po opuszczonym.
      final repeated = idle.repeat();
      expect(repeated.stageAt(_day(30)), PlanStage.running);
      expect(repeated.weekAt(_day(30))!.number, 2);
    });

    test('plan bez tygodni albo bez początku nie pyta', () {
      expect(IdleWeeks.of(receivedPlan(), const [], _day(28)), isNull);
      expect(IdleWeeks.of(_planned(), const [], _day(28)), isNull);
    });

    test('tydzień wolny w planie nie jest opuszczony', () {
      final workouts = receivedPlan().workouts;
      final withBreak = plan.copyWith(
        blocks: [
          PlanBlock(weeks: 1, workouts: workouts),
          PlanBlock(name: 'Wolne', weeks: 1, workouts: const []),
          PlanBlock(weeks: 2, workouts: workouts),
        ],
      );
      expect(IdleWeeks.of(withBreak, [done(7)], _day(21)), isNull);
      expect(IdleWeeks.of(withBreak, [done(7)], _day(28))!.weeks, [_week(21)]);
    });
  });

  group('treningi na dziś', () {
    List<String> agenda(
      TrainingPlan plan,
      DateTime now, [
      List<CompletedWorkout> history = const [],
    ]) => [
      for (final item in weekAgenda(plan, history, now))
        '${item.workout.name}${item.isToday ? ' dziś' : ''}'
            '${item.doneAt == null ? '' : ' ${item.doneAt!.day}'}',
    ];

    test('dzisiejszy stoi na górze, reszta w kolejności z planu', () {
      // Środa: trening B.
      expect(agenda(receivedPlan(), _day(16)), ['B dziś', 'A', 'C']);
      expect(agenda(receivedPlan(), _day(17)), ['A', 'B', 'C']);
      expect(agenda(receivedPlan(days: false), _day(16)), ['A', 'B', 'C']);
    });

    test('zrobiony w tym tygodniu ma datę i nie wraca na górę', () {
      final plan = receivedPlan();
      final history = [
        workoutFrom(plan, 'A', _day(7)),
        workoutFrom(plan, 'A', _day(14)),
        workoutFrom(plan, 'B', _day(16, 8)),
      ];
      expect(agenda(plan, _day(16), history), ['A 14', 'B 16', 'C']);
      // Powtórzony w tym samym tygodniu ma datę ostatniego razu, niezależnie
      // od kolejności historii.
      final again = workoutFrom(plan, 'A', _day(17));
      for (final all in [
        [...history, again],
        [again, ...history],
      ]) {
        expect(agenda(plan, _day(17), all), ['A 17', 'B 16', 'C']);
      }
    });

    test('przed startem planu nic nie jest na dziś', () {
      final plan = _planned(schedule: PlanSchedule(start: _week(21)));
      expect(agenda(plan, _day(14)), ['A', 'B', 'C']);
      expect(agenda(plan, _day(21)), ['A dziś', 'B', 'C']);
    });
  });
}

/// Plan od trenera z jednym blokiem i treningami w poniedziałek, środę
/// i piątek.
TrainingPlan _planned({PlanSchedule? schedule, int weeks = 8}) {
  final plan = receivedPlan();
  return plan.copyWith(
    blocks: [PlanBlock(weeks: weeks, workouts: plan.workouts)],
    schedule: () => schedule,
  );
}
