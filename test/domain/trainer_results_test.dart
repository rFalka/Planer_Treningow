import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/plan_block.dart';
import 'package:planer_treningow/domain/plan_schedule.dart';
import 'package:planer_treningow/domain/result_sharing.dart';
import 'package:planer_treningow/domain/skipped_workout.dart';
import 'package:planer_treningow/domain/strength_test.dart';
import 'package:planer_treningow/domain/trainer_results.dart';
import 'package:planer_treningow/domain/training_week.dart';
import 'package:planer_treningow/domain/weekday.dart';
import 'package:planer_treningow/domain/week_results.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/domain/training_plan.dart';

import '../client_results.dart';
import '../heart_rate.dart';

/// Dzień grudnia 2026; 7, 14 i 21 to poniedziałki.
DateTime _day(int day, [int hour = 18]) => DateTime(2026, 12, day, hour);

final _plan = receivedPlan();

CompletedWorkout _done(String name, int day, {TrainingPlan? plan}) =>
    workoutFrom(plan ?? _plan, name, _day(day));

TrainerResults _results(
  List<CompletedWorkout> history, {
  List<TrainingPlan>? plans,
  ResultSharing sharing = const ResultSharing.none(),
}) => TrainerResults.of(plans ?? [_plan], history, sharing).single;

/// Krótki zapis tygodnia, np. „14: A C, bez B”.
String _describe(WeekResults week) => [
  '${week.week.monday.day}:',
  if (week.done.isNotEmpty)
    week.done.map((workout) => workout.origin!.workoutName).join(' ')
  else
    '-',
  if (week.skipped.isNotEmpty)
    'bez ${week.skipped.map((workout) => workout.workoutName).join(' ')}',
].join(' ');

/// Ustawienia podopiecznego po wysłaniu wyników do tygodnia z dniem [day].
ResultSharing _afterSending(
  TrainerResults results,
  int day, {
  required DateTime at,
}) => const ResultSharing.none().withSent(
  results.planIds,
  results.markOf(TrainingWeek.of(_day(day)), at: at),
);

List<String> _ready(TrainerResults results, DateTime now) =>
    results.readyAt(now).map(_describe).toList();

void main() {
  test('tętno dołączone po wysłaniu znowu daje tydzień do wysłania', () {
    final history = [_done('A', 14), _done('B', 16), _done('C', 18)];
    final sharing = _afterSending(_results(history), 14, at: _day(18, 20));
    expect(_results(history, sharing: sharing).readyAt(_day(20)), isEmpty);

    final track = trackOf(_day(16), [(60, 150)], addedAt: _day(19));
    history[1] = history[1].withHeartRate(track);
    final results = _results(history, sharing: sharing);
    expect(_ready(results, _day(20)), ['14: A B C']);
    final resent = sharing.withSent(
      results.planIds,
      results.markOf(TrainingWeek.of(_day(14)), at: _day(20)),
    );
    expect(_results(history, sharing: resent).readyAt(_day(20)), isEmpty);
  });

  group('kiedy tydzień jest gotowy', () {
    test('po ostatnim treningu tygodnia', () {
      final monday = [_done('A', 14)];
      final wednesday = [...monday, _done('B', 16)];
      final friday = [...wednesday, _done('C', 18)];
      expect(_ready(_results(monday), _day(14, 19)), isEmpty);
      expect(_ready(_results(wednesday), _day(16, 19)), isEmpty);
      expect(_ready(_results(wednesday), _day(18, 12)), isEmpty);
      expect(_ready(_results(friday), _day(18, 19)), ['14: A B C']);
    });

    test('po ostatnim treningu także wtedy, gdy wcześniejszy wypadł', () {
      final history = [_done('A', 14), _done('C', 18)];
      expect(_ready(_results(history), _day(18, 19)), ['14: A C bez B']);
    });

    test('gdy minie dzień ostatniego treningu, a nie został zrobiony', () {
      final history = [_done('A', 14), _done('B', 16)];
      expect(_ready(_results(history), _day(18, 23)), isEmpty);
      expect(_ready(_results(history), _day(19, 0)), ['14: A B bez C']);
    });

    test('po zamianie dni czeka na oba treningi', () {
      // Piątkowy trening w środę, a środowy w piątek.
      final early = [_done('A', 14), _done('C', 16)];
      expect(_ready(_results(early), _day(17)), isEmpty);
      expect(_ready(_results([...early, _done('B', 18)]), _day(18, 19)), [
        '14: A C B',
      ]);
    });

    test('plan bez dni czeka do niedzieli albo do ostatniego treningu', () {
      final plan = receivedPlan(days: false);
      final two = [_done('A', 14, plan: plan), _done('C', 18, plan: plan)];
      final results = _results(two, plans: [plan]);
      expect(_ready(results, _day(20, 23)), isEmpty);
      expect(_ready(results, _day(21, 0)), ['14: A C bez B']);
      final all = [...two, _done('B', 19, plan: plan)];
      expect(_ready(_results(all, plans: [plan]), _day(19, 19)), ['14: A C B']);
    });

    test('plan bez dni ćwiczony częściej, niż ma treningów', () {
      final plan = receivedPlan(
        workouts: [
          Workout(name: 'A', mainExercises: [squat]),
          Workout(name: 'B', mainExercises: [squat]),
        ],
      );
      final before = [
        _done('A', 7, plan: plan),
        _done('B', 9, plan: plan),
        _done('A', 11, plan: plan),
      ];
      final sharing = ResultSharing(
        sent: {
          'plan-trenera': SentMark(
            week: TrainingWeek.of(_day(7)),
            at: _day(11, 20),
          ),
        },
      );
      TrainerResults after(List<CompletedWorkout> history) =>
          _results([...before, ...history], plans: [plan], sharing: sharing);
      final two = [_done('B', 14, plan: plan), _done('A', 16, plan: plan)];
      expect(_ready(after(two), _day(16, 19)), isEmpty);
      expect(_ready(after(two), _day(21)), ['14: B A']);
      expect(_ready(after([...two, _done('B', 18, plan: plan)]), _day(18)), [
        '14: B A B',
      ]);
    });

    test('nadrobiony trening nie jest opuszczony', () {
      final history = [_done('A', 14), _done('C', 18), _done('B', 19)];
      expect(_ready(_results(history), _day(19, 19)), ['14: A C B']);
    });

    test('trening w taperze albo lżejszym tygodniu poznaje po planie', () {
      final tapered = CompletedWorkout(
        workoutName: 'C · taper',
        startedAt: _day(18),
        finishedAt: _day(18, 19),
        origin: _plan.originOf('C'),
        logs: _done('C', 18).logs,
      );
      final history = [_done('A', 14), _done('B', 16), tapered];
      expect(_ready(_results(history), _day(18, 19)), ['14: A B C']);
    });
  });

  group('opuszczone treningi', () {
    test('w trakcie tygodnia tylko te, których dzień już minął', () {
      final results = _results([_done('A', 7), _done('B', 16)]);
      final current = results.unsentAt(_day(17)).last;
      expect(_describe(current), '14: B bez A');
    });

    test('cały tydzień bez treningu', () {
      final results = _results([_done('A', 7), _done('B', 9), _done('C', 11)]);
      expect(_ready(results, _day(18, 23)), ['7: A B C']);
      expect(_ready(results, _day(19)), ['7: A B C', '14: - bez A B C']);
    });

    test('po 4 tygodniach bez treningu przestaje pytać', () {
      final history = [_done('A', 7), _done('B', 9), _done('C', 11)];
      final later = DateTime(2027, 3);
      expect(_results(history).readyAt(later), hasLength(1 + 4));
      final back = [...history, workoutFrom(_plan, 'A', DateTime(2027, 3, 1))];
      final weeks = _results(back).unsentAt(DateTime(2027, 3, 1, 20));
      expect(weeks, hasLength(1 + 4 + 1));
      expect(weeks.last.done, hasLength(1));
    });

    test('nie wymaga treningów sprzed wysłania planu ani z tego dnia', () {
      // Trener wysłał plan w środę wieczorem, pierwszy trening jest w piątek.
      final plan = receivedPlan(sharedAt: _day(16, 21));
      final friday = _done('C', 18, plan: plan);
      final first = _results([friday], plans: [plan]);
      expect(_ready(first, _day(18, 19)), ['14: C']);

      // Od następnego tygodnia liczy się cały plan.
      final results = _results(
        [friday, _done('C', 25, plan: plan)],
        plans: [plan],
      );
      expect(_ready(results, _day(25, 19)).last, '21: C bez A B');
    });

    test('nowa wersja planu nie zmienia minionych tygodni', () {
      final history = [_done('A', 7), _done('B', 9), _done('C', 11)];
      final renamed = receivedPlan(
        sharedAt: _day(13),
        workouts: [
          Workout(name: 'X', day: Weekday.tuesday, mainExercises: [squat]),
          Workout(name: 'C', day: Weekday.friday, mainExercises: [squat]),
        ],
      );
      final results = _results(history, plans: [renamed]);
      expect(_ready(results, _day(14)), ['7: A B C']);
      expect(_ready(results, _day(19)).last, '14: - bez X C');
    });

    test('pamięta powód wybrany przez podopiecznego', () {
      final week = TrainingWeek.of(_day(14));
      final skipped = SkippedWorkout(
        week: week,
        planId: 'plan-trenera',
        workoutName: 'B',
      );
      final sharing = const ResultSharing.none().withReason([
        skipped,
      ], const SkipReason(SkipCause.illness));
      final results = _results([
        _done('A', 14),
        _done('C', 18),
      ], sharing: sharing);
      expect(
        results.readyAt(_day(18)).single.skipped.single.reason?.cause,
        SkipCause.illness,
      );
    });
  });

  group('plan podzielony na tygodnie', () {
    final start = TrainingWeek.of(_day(7));

    /// Zwykły tydzień, a po nim deload bez środowego treningu.
    TrainingPlan weekly({List<TrainingWeek> repeated = const []}) {
      final base = receivedPlan();
      final [a, _, c] = base.workouts;
      return base.copyWith(
        blocks: [
          PlanBlock(weeks: 1, workouts: base.workouts),
          PlanBlock(weeks: 1, isDeload: true, workouts: [a, c]),
        ],
        schedule: () => PlanSchedule(start: start, repeated: repeated),
      );
    }

    test('tydzień wymaga tylko treningów ze swojego bloku', () {
      final plan = weekly();
      final results = _results(
        [
          for (final (name, day) in [
            ('A', 7),
            ('B', 9),
            ('C', 11),
            ('A', 14),
            ('C', 18),
          ])
            _done(name, day, plan: plan),
        ],
        plans: [plan],
      );
      expect(_ready(results, _day(18, 19)), ['7: A B C', '14: A C']);
      // Po końcu planu nic już nie jest przewidziane.
      expect(_ready(results, _day(28)), ['7: A B C', '14: A C']);
    });

    test('opuszczony i powtórzony tydzień ma swoje powody', () {
      final plan = weekly(repeated: [start.next]);
      final results = _results(
        [
          for (final (name, day) in [
            ('A', 7),
            ('B', 9),
            ('C', 11),
            ('A', 21),
            ('C', 25),
          ])
            _done(name, day, plan: plan),
        ],
        plans: [plan],
      );
      expect(_ready(results, _day(25, 19)), [
        '7: A B C',
        '14: - bez A C',
        '21: A C',
      ]);
    });
  });

  group('test w planie', () {
    TrainingPlan withTest(int day, {TaperMode taper = TaperMode.days7}) =>
        receivedPlan(
          tests: [
            TestDay(
              date: _day(day),
              taper: taper,
              exercises: [
                TestedExercise(name: 'Squat', kind: TestKind.oneRepMax),
              ],
            ),
          ],
        );

    test('tydzień kończy się testem, bez treningów tuż przed nim', () {
      final plan = withTest(19);
      final history = [_done('A', 14, plan: plan), _done('B', 16, plan: plan)];
      final before = _results(history, plans: [plan]);
      expect(_ready(before, _day(16, 20)), isEmpty);
      final after = _results(
        [...history, testFrom(plan, _day(19))],
        plans: [plan],
      );
      expect(_ready(after, _day(19, 20)), ['14: A B Test']);
      expect(_ready(before, _day(20)), ['14: A B bez Test']);
    });

    test('po teście nie wymaga reszty tygodnia', () {
      final plan = withTest(16);
      final history = [
        _done('A', 7, plan: plan),
        _done('B', 9, plan: plan),
        _done('C', 11, plan: plan),
        testFrom(plan, _day(16)),
      ];
      final results = _results(history, plans: [plan]);
      expect(_ready(results, _day(16, 20)), ['7: A B C', '14: Test']);
    });

    test('z własnym taperem trenera liczą się wszystkie dni', () {
      final plan = withTest(18, taper: TaperMode.own);
      final history = [_done('A', 14, plan: plan), testFrom(plan, _day(18))];
      final results = _results(history, plans: [plan]);
      expect(_ready(results, _day(18, 20)), ['14: A Test bez B']);
    });
  });

  group('co już poszło', () {
    final week = [_done('A', 14), _done('B', 16), _done('C', 18)];

    test('po wysłaniu nic nie czeka', () {
      final sharing = _afterSending(_results(week), 14, at: _day(18, 20));
      final after = _results(week, sharing: sharing);
      expect(after.readyAt(_day(18, 21)), isEmpty);
      expect(after.readyAt(_day(20)), isEmpty);
      expect(after.unsentAt(_day(21)), isEmpty);
      expect(after.weeksAt(_day(21)), hasLength(1));
    });

    test('nadrobiony później trening wraca razem z całym tygodniem', () {
      final sharing = _afterSending(
        _results([week[0], week[2]]),
        14,
        at: _day(18, 20),
      );
      final results = _results([
        week[0],
        week[2],
        _done('B', 19),
      ], sharing: sharing);
      expect(_ready(results, _day(19, 20)), ['14: A C B']);
    });

    test('tydzień wysłany w środę czeka na resztę', () {
      final sent = _afterSending(_results([week[0]]), 14, at: _day(16, 9));
      expect(sent.sent['plan-trenera']?.isWhole, isFalse);
      // Potem już bez treningu: powody też mają dotrzeć.
      final idle = _results([week[0]], sharing: sent);
      expect(idle.readyAt(_day(17)), isEmpty);
      expect(_ready(idle, _day(19)), ['14: A bez B C']);
    });

    test('wysłanie minionego tygodnia nie obejmuje nowego treningu', () {
      final history = [...week, _done('A', 21)];
      final results = _results(history);
      expect(_ready(results, _day(21, 20)), ['14: A B C']);
      final sharing = _afterSending(results, 14, at: _day(21, 20));
      final after = _results(history, sharing: sharing);
      expect(after.readyAt(_day(21, 21)), isEmpty);
      expect(_describe(after.unsentAt(_day(21, 21)).single), '21: A');
    });

    test('zmiana planu po wysłaniu nie przywraca tygodnia', () {
      final sharing = _afterSending(_results(week), 14, at: _day(18, 20));
      final changed = receivedPlan(
        sharedAt: _day(18, 22),
        workouts: [
          Workout(name: 'Nowy', day: Weekday.saturday, mainExercises: [squat]),
        ],
      );
      final after = _results(week, plans: [changed], sharing: sharing);
      expect(after.readyAt(_day(20)), isEmpty);
    });

    test('trening przez północ z niedzieli jest w wysłanym tygodniu', () {
      final late = CompletedWorkout(
        workoutName: 'C',
        startedAt: DateTime(2026, 12, 20, 23, 30),
        finishedAt: DateTime(2026, 12, 21, 0, 30),
        origin: _plan.originOf('C'),
        logs: week.first.logs,
      );
      final history = [week[0], week[1], late];
      final sharing = _afterSending(_results(history), 14, at: _day(21, 8));
      expect(
        _results(history, sharing: sharing).unsentAt(_day(21, 9)),
        isEmpty,
      );
    });
  });

  group('trenerzy', () {
    test('własne treningi nie trafiają do trenera', () {
      final own = CompletedWorkout(
        workoutName: 'Mój',
        startedAt: _day(15),
        finishedAt: _day(15, 19),
        logs: _done('A', 14).logs,
      );
      expect(TrainerResults.of([_plan], [own], const ResultSharing.none()), [
        isA<TrainerResults>(),
      ]);
      expect(_results([own]).weeksAt(_day(21)), isEmpty);
    });

    test('dwa plany jednego trenera to jedna wysyłka', () {
      final other = receivedPlan(
        id: 'bieganie',
        workouts: [
          Workout(name: 'Bieg', day: Weekday.sunday, mainExercises: [squat]),
        ],
      );
      final history = [
        _done('A', 14),
        _done('B', 16),
        _done('C', 18),
        _done('Bieg', 20, plan: other),
      ];
      final results = _results(history, plans: [_plan, other]);
      expect(_ready(results, _day(20, 20)), ['14: A B C Bieg']);
      final sharing = _afterSending(results, 14, at: _day(20, 20));
      expect(sharing.sent.keys, {'plan-trenera', 'bieganie'});
    });

    test('dwóch trenerów dostaje osobne wyniki', () {
      final other = receivedPlan(id: 'inny', author: 'Anna');
      final all = TrainerResults.of(
        [_plan, other],
        [_done('A', 14), _done('A', 15, plan: other)],
        const ResultSharing.none(),
      );
      expect(all.map((results) => results.trainer), ['Jan Kubasiak', 'Anna']);
      expect(
        all.map((results) => results.weeksAt(_day(16)).single.done.length),
        [1, 1],
      );
    });

    test('wyniki z usuniętego planu nadal czekają na wysłanie', () {
      final results = TrainerResults.of(const [], [
        _done('A', 14),
      ], const ResultSharing.none()).single;
      expect(results.trainer, 'Jan Kubasiak');
      expect(_ready(results, _day(14, 20)), ['14: A']);
    });

    test('zmiana podpisu trenera nie dzieli wyników', () {
      final renamed = receivedPlan(author: 'Jan');
      final results = TrainerResults.of(
        [renamed],
        [_done('A', 14), _done('B', 16, plan: renamed)],
        const ResultSharing.none(),
      );
      expect(results.single.trainer, 'Jan');
      expect(results.single.unsentAt(_day(17)).single.done, hasLength(2));
    });
  });
}
