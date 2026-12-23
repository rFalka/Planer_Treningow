import 'dart:async';

import '../domain/client.dart';
import 'heart_rate_json.dart';
import 'history_repository.dart';
import 'json_fields.dart';
import 'json_store.dart';
import 'results_json.dart';

/// Podopieczni trenera z wynikami, które przysłali.
abstract interface class ClientRepository implements DamageReport {
  /// Zdarzenie po każdej zmianie, żeby lista odświeżyła się także po dodaniu
  /// wyników z innej zakładki.
  Stream<void> get changes;

  /// Wszyscy podopieczni według nazwy.
  Future<List<Client>> loadAll();

  /// Zapisuje nową osobę albo zastępuje osobę o tym samym identyfikatorze.
  Future<void> save(Client client);

  Future<void> delete(Client client);
}

/// Podopieczni zapisani w [JsonStore], każdy z wynikami w jednym wpisie.
class StoredClientRepository implements ClientRepository {
  StoredClientRepository(this._store);

  final JsonStore _store;
  final _changes = StreamController<void>.broadcast();

  @override
  Stream<void> get changes => _changes.stream;

  @override
  Future<List<Client>> loadAll() async {
    final clients = await _store.readSound(clientFromJson);
    return clients
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  @override
  Future<void> save(Client client) async {
    await _store.write(client.id, clientToJson(client));
    _changes.add(null);
  }

  @override
  Future<void> delete(Client client) async {
    await _store.delete(client.id);
    _changes.add(null);
  }

  @override
  Future<List<DamagedEntry>> loadDamaged() =>
      _store.findDamaged(clientFromJson);

  @override
  Future<void> deleteDamaged(DamagedEntry entry) => _store.delete(entry.name);
}

Map<String, Object?> clientToJson(Client client) => {
  'id': client.id,
  'name': client.name,
  'senders': client.senderIds.toList(),
  'lastReportAt': client.lastReportAt.toUtc().toIso8601String(),
  'workouts': [
    for (final workout in client.workouts) completedWorkoutToJson(workout),
  ],
  if (client.skipped.isNotEmpty)
    'skipped': [for (final workout in client.skipped) skippedToJson(workout)],
  if (client.heartRateZones case final zones?) 'zones': zonesToJson(zones),
  if (client.sentZones case final zones? when zones != client.heartRateZones)
    'sentZones': zonesToJson(zones),
};

Client clientFromJson(Object? json) {
  final fields = JsonFields.of(json);
  return Client(
    id: fields.text('id'),
    name: fields.text('name'),
    senderIds: fields.list<String>('senders'),
    lastReportAt: fields.dateTime('lastReportAt'),
    workouts: [
      for (final workout in fields.list<Object>('workouts'))
        completedWorkoutFromJson(workout),
    ],
    skipped: fields.objects('skipped').map(skippedFromFields),
    heartRateZones: zonesFrom(fields.optionalObject('zones')),
    sentZones: zonesFrom(fields.optionalObject('sentZones')),
  );
}
