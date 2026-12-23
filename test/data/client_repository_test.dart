import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/data/client_repository.dart';
import 'package:planer_treningow/data/json_file_store.dart';
import 'package:planer_treningow/domain/client.dart';
import 'package:planer_treningow/domain/skipped_workout.dart';
import 'package:planer_treningow/domain/training_week.dart';

import '../client_results.dart';

Client _client(String id, String name) => Client(
  id: id,
  name: name,
  senderIds: {'telefon-$id', 'tablet-$id'},
  lastReportAt: DateTime(2026, 12, 20, 20, 15),
  workouts: [
    workoutFrom(
      receivedPlan(),
      'A',
      DateTime(2026, 12, 14, 18),
      comment: 'Dobrze poszło',
    ),
  ],
  skipped: [
    SkippedWorkout(
      week: TrainingWeek.of(DateTime(2026, 12, 14)),
      planId: 'plan-trenera',
      workoutName: 'B',
      reason: const SkipReason(SkipCause.illness),
    ),
  ],
);

void main() {
  late Directory directory;
  late ClientRepository repository;

  setUp(() {
    final temporary = Directory.systemTemp.createTempSync('podopieczni_');
    addTearDown(() => temporary.deleteSync(recursive: true));
    directory = Directory('${temporary.path}/podopieczni');
    repository = StoredClientRepository(JsonFileStore(() async => directory));
  });

  test('zapisuje podopiecznego z wynikami i odczytuje według nazwy', () async {
    expect(await repository.loadAll(), isEmpty);
    await repository.save(_client('2', 'piotr'));
    await repository.save(_client('1', 'Anna'));
    final clients = await repository.loadAll();
    expect(clients.map((client) => client.name), ['Anna', 'piotr']);

    final anna = clients.first;
    expect(anna.senderIds, {'telefon-1', 'tablet-1'});
    expect(anna.lastReportAt, DateTime(2026, 12, 20, 20, 15));
    expect(anna.workouts.single.comment, 'Dobrze poszło');
    expect(anna.workouts.single.assigned?.workoutName, 'A');
    expect(anna.skipped, _client('1', 'Anna').skipped);
  });

  test('zmiana zastępuje wpis i daje znać ekranom', () async {
    final changes = <void>[];
    final subscription = repository.changes.listen(changes.add);
    addTearDown(subscription.cancel);
    final client = _client('1', 'Anna');
    await repository.save(client);
    await repository.save(client.renamed('Ania'));
    expect((await repository.loadAll()).single.name, 'Ania');
    await repository.delete(client);
    expect(await repository.loadAll(), isEmpty);
    expect(changes, hasLength(3));
  });

  test('uszkodzony wpis nie blokuje pozostałych i da się usunąć', () async {
    await repository.save(_client('1', 'Anna'));
    File('${directory.path}/zly.json').writeAsStringSync('{"id": 1}');
    expect(await repository.loadAll(), hasLength(1));
    final damaged = await repository.loadDamaged();
    expect(damaged, hasLength(1));
    await repository.deleteDamaged(damaged.single);
    expect(await repository.loadDamaged(), isEmpty);
  });
}
