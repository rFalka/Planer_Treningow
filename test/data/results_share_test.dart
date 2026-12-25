import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/data/plan_share.dart';
import 'package:planer_treningow/data/results_share.dart';
import 'package:planer_treningow/domain/client.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/heart_rate_zones.dart';
import 'package:planer_treningow/domain/skipped_workout.dart';
import 'package:planer_treningow/domain/training_week.dart';
import 'package:planer_treningow/domain/workout_variant.dart';
import 'package:planer_treningow/ui/formatting.dart';

import '../client_results.dart';
import '../endurance.dart';
import '../heart_rate.dart';

const _code = ResultsCode();
final _plan = receivedPlan();

ClientReport _report({
  int workouts = 3,
  List<SkippedWorkout> skipped = const [],
}) => ClientReport(
  senderId: 'telefon-anny',
  name: 'Anna Nowak',
  sentAt: DateTime(2026, 12, 18, 19, 45, 30),
  workouts: [
    for (var index = 0; index < workouts; index++)
      workoutFrom(
        _plan,
        const ['A', 'B', 'C'][index % 3],
        DateTime(2026, 12, 14 + index, 18, 5),
        bodyWeightKg: 80.5,
        comment: index == 0 ? 'Bark bolał\nw 2. serii' : '',
        weightKg: 100 + 1.25 * index,
      ),
  ],
  skipped: skipped,
);

Matcher _fails(String text) => throwsA(
  isA<StorageException>().having(
    (error) => error.message,
    'message',
    contains(text),
  ),
);

/// Wiadomość ze zmienionej aplikacji: bez treningów i powodów.
class _EmptyResults extends ResultsCode {
  const _EmptyResults();

  @override
  Map<String, Object?> toJson(ClientReport content) => {
    'sender': 'a',
    'name': 'A',
    'sentAt': '2026-12-18T18:00:00Z',
  };
}

void main() {
  test('kod odtwarza wyniki, komentarze i powody', () {
    final week = TrainingWeek.of(DateTime(2026, 12, 14));
    final code = _code.encode(
      _report(
        skipped: [
          SkippedWorkout(
            week: week,
            planId: 'plan-trenera',
            workoutName: 'D',
            reason: const SkipReason(SkipCause.other, 'Wyjazd służbowy'),
          ),
          SkippedWorkout(week: week, planId: 'plan-trenera', workoutName: 'E'),
        ],
      ),
    );
    expect(code, startsWith('WYNIKI1.'));
    final read = _code.decode(code);

    expect(read.senderId, 'telefon-anny');
    expect(read.name, 'Anna Nowak');
    expect(read.sentAt, DateTime(2026, 12, 18, 19, 45, 30));
    expect(read.workouts, hasLength(3));
    final first = read.workouts.first;
    expect(first.startedAt, DateTime(2026, 12, 14, 18, 5));
    expect(first.bodyWeightKg, 80.5);
    expect(first.comment, 'Bark bolał\nw 2. serii');
    expect(first.origin?.planId, 'plan-trenera');
    expect(first.origin?.planName, 'Siła');
    expect(first.origin?.workoutName, 'A');
    expect(first.logs.single.results.first.weightKg, 100);
    expect(first.logs.single.results.last.reserve, 1);
    expect(first.logs.single.exercise?.reserveTargets, [2]);
    expect(read.skipped.first.week, week);
    expect(read.skipped.first.reason?.label, 'Wyjazd służbowy');
    expect(read.skipped.last.reason, isNull);
  });

  test('tętno idzie razem ze strefami', () {
    final start = DateTime(2026, 12, 14, 18);
    // Sekunda po sekundzie coś innego, jak w prawdziwym pomiarze.
    final track = trackOf(start, [
      for (var second = 0; second < 3000; second++)
        (1, 110 + (second ~/ 40) % 50 + second * 7 % 3),
      (30, 0),
      (30, 150),
    ]);
    final zones = HeartRateZones(190, const [95, 120, 133, 152, 171]);
    final code = _code.encode(
      ClientReport(
        senderId: 'telefon-anny',
        name: 'Anna Nowak',
        sentAt: DateTime(2026, 12, 18, 19),
        workouts: [
          enduranceWorkout(endurance('30 min Z2'), start).withHeartRate(track),
        ],
        heartRateZones: zones,
      ),
    );
    expect(code, startsWith('WYNIKI2.'));
    final read = _code.decode(code);
    expect(read.workouts.single.heartRate, track);
    expect(read.heartRateZones, zones);
    expect(_code.decode(_code.encode(_report())).heartRateZones, isNull);
  });

  test('pomija uwagi do ćwiczeń, bo trener ma je w planie', () {
    final read = _code.decode(_code.encode(_report()));
    expect(read.workouts.first.logs.single.exercise?.notes, isEmpty);
  });

  test('zachowuje odmianę treningu i ulgę po przerwie', () {
    final base = _report().workouts.first;
    final special = CompletedWorkout(
      workoutName: 'A · taper',
      startedAt: base.startedAt,
      finishedAt: base.finishedAt,
      variant: WorkoutVariant.taper,
      origin: base.origin,
      logs: [
        ExerciseLog(
          exerciseName: 'Squat',
          results: base.logs.single.results,
          exercise: squat,
          relief: 0.05,
        ),
      ],
    );
    final read = _code.decode(
      _code.encode(
        ClientReport(
          senderId: 'a',
          name: 'A',
          sentAt: base.finishedAt,
          workouts: [special],
        ),
      ),
    );
    expect(read.workouts.single.variant, WorkoutVariant.taper);
    expect(read.workouts.single.logs.single.relief, 0.05);
  });

  test('tydzień mieści się w jednej wiadomości', () {
    expect(_code.encode(_report()).length, lessThan(900));
    expect(_code.encode(_report(workouts: 12)).length, lessThan(2000));
  });

  test('wiadomość mówi, od kogo i z kiedy są wyniki, i daje się wkleić', () {
    final message = resultsMessage(
      _report(),
      describeWeeks: (first, last) => formatWeeks(first, last),
    );
    expect(message, startsWith('Wyniki treningów: Anna Nowak, 14–20 gru.'));
    expect(message, contains('„Wklej kod”'));
    expect(_code.decode(message).workouts, hasLength(3));
  });

  group('zły kod', () {
    final code = _code.encode(_report());

    test('ucięty albo zmieniony prosi o całą wiadomość', () {
      expect(
        () => _code.decode(code.substring(0, code.length - 20)),
        _fails('Skopiuj całą wiadomość od podopiecznego'),
      );
      final middle = code.length ~/ 2;
      final changed =
          code.substring(0, middle) +
          (code[middle] == 'A' ? 'B' : 'A') +
          code.substring(middle + 1);
      expect(() => _code.decode(changed), _fails('uszkodzony'));
    });

    test('brak kodu, nowsza wersja i dwa kody naraz', () {
      expect(() => _code.decode('Hej, zrobione!'), _fails('nie ma kodu'));
      expect(
        () => _code.decode('WYNIKI${_code.version + 1}.abc.'),
        _fails('nowszej wersji'),
      );
      expect(() => _code.decode('$code\n\n$code'), _fails('kilka kodów'));
    });

    test('kod planu i kod wyników się nie mylą', () {
      final plan = planShareMessage(_plan, sharedAt: DateTime(2026, 12, 20));
      expect(_code.isIn(code), isTrue);
      expect(_code.isIn(plan), isFalse);
      expect(const PlanCode().isIn(plan), isTrue);
      expect(const PlanCode().isIn(code), isFalse);
    });

    test('wiadomość bez treningów i powodów nie przejdzie', () {
      expect(
        () => _code.decode(const _EmptyResults().encode(_report())),
        throwsA(isA<AppException>()),
      );
    });
  });
}
