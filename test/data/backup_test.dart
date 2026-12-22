import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/data/backup.dart';
import 'package:planer_treningow/data/json_store.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/set_result.dart';
import 'package:planer_treningow/domain/workout.dart';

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

void main() {
  final created = DateTime(2026, 12, 19, 18);

  test('plik odczytuje się z powrotem bez strat', () {
    final copy = Backup(plans: [shortPlan], history: [_done(1)]);
    final read = decodeBackup(encodeBackup(copy, createdAt: created));
    expect(read.plans.single.name, 'Plan testowy');
    expect(read.plans.single.workouts.single.steps, hasLength(3));
    expect(read.history.single.logs.single.results.single.weightKg, 100);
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
    late BackupService service;

    setUp(() {
      plans = FakePlanRepository([shortPlan]);
      history = FakeHistoryRepository()..saved.add(_done(1));
      service = BackupService(plans: plans, history: history);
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
      expect(additions.plans, isEmpty);
      expect(additions.history, isEmpty);
    });
  });
}
