import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/data/backup.dart';
import 'package:planer_treningow/data/json_store.dart';
import 'package:planer_treningow/domain/client.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/ramp_up.dart';
import 'package:planer_treningow/domain/result_sharing.dart';
import 'package:planer_treningow/domain/set_result.dart';
import 'package:planer_treningow/domain/training_week.dart';
import 'package:planer_treningow/domain/training_plan.dart';
import 'package:planer_treningow/domain/workout.dart';

import '../client_results.dart';
import '../endurance.dart';
import '../ui/fakes.dart';

CompletedWorkout _done(int day) => CompletedWorkout(
  workoutName: 'A',
  startedAt: DateTime(2026, 12, day, 18),
  finishedAt: DateTime(2026, 12, day, 19),
  logs: [
    ExerciseLog(
      exerciseName: 'Squat',
      results: [SetResult(measure: Measure.reps, value: 5, weightKg: 100)],
    ),
  ],
);

String _id(int index) => 'nowy-$index';

Client _client({String id = 'anna', List<int> days = const [14]}) => Client(
  id: id,
  name: 'Anna',
  senderIds: const {'telefon-anny'},
  lastReportAt: DateTime(2026, 12, 20),
  workouts: [
    for (final day in days)
      workoutFrom(receivedPlan(), 'A', DateTime(2026, 12, day, 18)),
  ],
);

final _sharing = ResultSharing(
  senderId: 'moj-telefon',
  sent: {
    'plan-trenera': SentMark(
      week: TrainingWeek.of(DateTime(2026, 12, 14)),
      at: DateTime(2026, 12, 18, 20),
    ),
  },
);

void main() {
  final created = DateTime(2026, 12, 19, 18);

  test('plik odczytuje się z powrotem bez strat', () {
    final copy = Backup(plans: [shortPlan], history: [_done(1)]);
    final read = decodeBackup(encodeBackup(copy, createdAt: created));
    expect(read.plans.single.name, 'Plan testowy');
    expect(read.plans.single.workouts.single.steps, hasLength(3));
    expect(read.history.single.logs.single.results.single.weightKg, 100);
    expect(read.clients, isEmpty);
    expect(read.sharing, const ResultSharing.none());
  });

  test('podopieczni i wysyłanie wyników są w kopii', () {
    final copy = Backup(
      plans: [],
      history: [],
      clients: [_client()],
      sharing: _sharing,
    );
    final read = decodeBackup(encodeBackup(copy, createdAt: created));
    expect(read.clients.single.name, 'Anna');
    expect(read.clients.single.workouts.single.origin?.workoutName, 'A');
    expect(read.sharing, _sharing);
  });

  test('cudzy albo nowszy plik daje zrozumiały komunikat', () {
    Object? error(List<int> bytes) {
      try {
        decodeBackup(utf8.encode(utf8.decode(bytes)));
      } on StorageException catch (error) {
        return error.message;
      }
      return null;
    }

    expect(error(utf8.encode('to nie JSON')), contains('nie jest kopią'));
    expect(error(utf8.encode('{"plans": []}')), contains('nie jest kopią'));
    final newer = jsonDecode(
      utf8.decode(
        encodeBackup(
          Backup(plans: [], history: []),
          createdAt: created,
        ),
      ),
    ) as Map<String, Object?>..['version'] = 99;
    expect(error(utf8.encode(jsonEncode(newer))), contains('nowszej wersji'));
  });

  test('nowa wersja kopii jest tylko dla ćwiczeń, które jej wymagają', () {
    int versionOf(Backup backup) {
      final json = jsonDecode(
        utf8.decode(encodeBackup(backup, createdAt: created)),
      );
      return (json as Map<String, Object?>)['version']! as int;
    }

    int version(Exercise exercise) => versionOf(
      Backup(
        plans: [
          TrainingPlan(
            id: 'plan',
            name: 'Plan',
            workouts: [
              Workout(name: 'A', mainExercises: [exercise]),
            ],
          ),
        ],
        history: [],
      ),
    );

    final sprints = endurance('6 × 30 s na maksa, 4 min');
    expect(version(endurance('6 × 2 min, 2 min Z1')), 1);
    expect(version(sprints), 2);
    // Takie ćwiczenie mogło też zostać w historii, własnej albo podopiecznego.
    final done = enduranceWorkout(sprints, created);
    expect(versionOf(Backup(plans: [], history: [done])), 2);
    final client = Client(
      id: 'anna',
      name: 'Anna',
      senderIds: const {'telefon-anny'},
      lastReportAt: created,
      workouts: [done],
    );
    expect(versionOf(Backup(plans: [], history: [], clients: [client])), 2);
    expect(versionOf(Backup(plans: [], history: [_done(1)])), 1);
    StrengthExercise squat(String rampUp) => StrengthExercise(
      name: 'Squat',
      reps: IntRange.exactly(5),
      tracksWeight: true,
      rampUp: RampUp.parse(rampUp, barKg: 20),
    );
    expect(version(squat('10 bar, 6 @ 60%')), 1);
    expect(version(squat('10 bar, 6 @ 60 kg')), 2);
  });

  test('kopia z datą, która nie jest datą, daje komunikat', () {
    final json = jsonDecode(
      utf8.decode(
        encodeBackup(
          Backup(plans: [], history: [_done(1)]),
          createdAt: created,
        ),
      ),
    ) as Map<String, Object?>;
    ((json['history']! as List).single as Map)['startedAt'] = 'wczoraj';
    expect(
      () => decodeBackup(utf8.encode(jsonEncode(json))),
      throwsA(isA<StorageException>()),
    );
  });

  group('wczytanie', () {
    late FakePlanRepository plans;
    late FakeHistoryRepository history;
    late FakeClientRepository clients;
    late BackupService service;

    setUp(() {
      plans = FakePlanRepository([shortPlan]);
      history = FakeHistoryRepository()..saved.add(_done(1));
      clients = FakeClientRepository();
      service = BackupService(plans: plans, history: history, clients: clients);
    });

    test('dodaje tylko to, czego brakuje', () async {
      final other = TrainingPlan(id: 'inny', name: 'Inny');
      final additions = await service.additionsFrom(
        Backup(plans: [shortPlan, other], history: [_done(1), _done(2)]),
        newId: _id,
      );
      expect(additions.plans.map((plan) => plan.id), ['inny']);
      expect(additions.history.map((workout) => workout.startedAt.day), [2]);

      await service.add(additions);
      expect(await plans.loadAll(), hasLength(2));
      expect(history.saved, hasLength(2));
    });

    test('zmieniony plan zostaje obok obecnego', () async {
      final older = shortPlan.copyWith(name: 'Plan sprzed zmian');
      final additions = await service.additionsFrom(
        Backup(plans: [older], history: []),
        newId: _id,
      );
      final added = additions.plans.single;
      expect(added.id, 'nowy-0');
      expect(added.name, 'Plan sprzed zmian (z kopii)');

      await service.add(additions);
      final names = [for (final plan in await plans.loadAll()) plan.name];
      expect(
        names,
        containsAll(['Plan testowy', 'Plan sprzed zmian (z kopii)']),
      );
    });

    test('ta sama stara kopia wczytana ponownie nic już nie dodaje', () async {
      final backup = Backup(
        plans: [shortPlan.copyWith(name: 'Plan sprzed zmian')],
        history: [],
      );
      var next = 0;
      for (var i = 0; i < 3; i++) {
        await service.add(
          await service.additionsFrom(backup, newId: (_) => 'z-${next++}'),
        );
      }
      expect(await plans.loadAll(), hasLength(2));
    });

    group('plan od trenera', () {
      TrainingPlan received(String id, int day) => shortPlan.receivedFrom(
        PlanSource(originId: 'u-trenera', sharedAt: DateTime(2026, 12, day)),
        id: id,
      );

      setUp(() async {
        await plans.delete(shortPlan);
        await plans.save(received('na-telefonie', 10));
      });

      test(
        'ta sama wersja pod innym identyfikatorem to ten sam plan',
        () async {
          final additions = await service.additionsFrom(
            Backup(plans: [received('na-starym-telefonie', 10)], history: []),
            newId: _id,
          );
          expect(additions.plans, isEmpty);
        },
      );

      test('starsza wersja z kopii zostaje własnym planem', () async {
        final additions = await service.additionsFrom(
          Backup(plans: [received('na-telefonie', 1)], history: []),
          newId: _id,
        );
        // Dwa plany z tym samym źródłem kłóciłyby się przy aktualizacji.
        expect(additions.plans.single.isFromTrainer, isFalse);
      });
    });

    test('uszkodzony wpis nie blokuje kopii, ale jest policzony', () async {
      plans.damaged.add(
        const DamagedEntry('zly', StorageException('Plik jest uszkodzony.')),
      );
      expect((await service.create()).plans, hasLength(1));
      expect(await service.countDamaged(), 1);
    });

    test('kopia zrobiona przed chwilą nic nie dodaje', () async {
      final copy = await service.create();
      final additions = await service.additionsFrom(copy, newId: _id);
      expect(additions.isEmpty, isTrue);
    });

    group('podopieczni', () {
      Future<BackupAdditions> additionsFrom(
        List<Client> saved, {
        ResultSharing own = const ResultSharing.none(),
      }) => service.additionsFrom(
        Backup(plans: [], history: [], clients: saved, sharing: _sharing),
        newId: _id,
        sharing: own,
      );

      test('nowa osoba i brakujące treningi się dodają', () async {
        await clients.save(_client(days: [14]));
        final additions = await additionsFrom([
          // Ta sama osoba na innym telefonie trenera miała inny identyfikator.
          _client(id: 'inny-numer', days: [7, 14]),
        ]);
        await service.add(additions);
        final saved = (await clients.loadAll()).single;
        expect(saved.id, 'anna');
        expect(saved.workouts, hasLength(2));
        expect((await additionsFrom([_client()])).clients, isEmpty);

        await clients.delete(saved);
        await service.add(await additionsFrom([_client()]));
        expect(await clients.loadAll(), hasLength(1));
      });

      test('wysyłanie wyników przechodzi tylko na nowy telefon', () async {
        expect((await additionsFrom([])).sharing, _sharing);
        final own = const ResultSharing.none().withSenderId('juz-wysylam');
        expect((await additionsFrom([], own: own)).sharing, isNull);
      });

      test('uszkodzony podopieczny jest policzony', () async {
        clients.damaged.add(
          const DamagedEntry('zly', StorageException('Plik jest uszkodzony.')),
        );
        expect(await service.countDamaged(), 1);
      });
    });
  });
}
