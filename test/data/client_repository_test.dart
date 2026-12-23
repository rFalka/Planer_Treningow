import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/data/client_repository.dart';
import 'package:planer_treningow/data/json_file_store.dart';
import 'package:planer_treningow/domain/client.dart';
import 'package:planer_treningow/domain/heart_rate_zones.dart';
import 'package:planer_treningow/domain/skipped_workout.dart';
import 'package:planer_treningow/domain/training_week.dart';

import '../client_results.dart';
import '../heart_rate.dart';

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
    ).withHeartRate(trackOf(DateTime(2026, 12, 14, 18), [(60, 150)])),
  ],
  skipped: [
    SkippedWorkout(
      week: TrainingWeek.of(DateTime(2026, 12, 14)),
      planId: 'plan-trenera',
      workoutName: 'B',
      reason: const SkipReason(SkipCause.illness),
    ),
  ],
  heartRateZones: HeartRateZones.fromMax(190),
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
    expect(anna.workouts.single.origin?.workoutName, 'A');
    expect(anna.skipped, _client('1', 'Anna').skipped);
    expect(anna.hasSameResultsAs(_client('1', 'Anna')), isTrue);
    expect(anna.workouts.single.heartRate, isNotNull);
    expect(anna.heartRateZones, HeartRateZones.fromMax(190));
  });

  test('pamięta strefy podopiecznego obok poprawki trenera', () async {
    final corrected = HeartRateZones.fromMax(200);
    await repository.save(_client('1', 'Anna').withHeartRateZones(corrected));
    final anna = (await repository.loadAll()).single;
    expect(anna.heartRateZones, corrected);
    expect(anna.sentZones, HeartRateZones.fromMax(190));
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
