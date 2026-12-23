@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/data/app_stores.dart';
import 'package:planer_treningow/data/indexed_db_store.dart';

import '../data/json_store_contract.dart';

/// Uruchamiane w przeglądarce: `flutter test --platform chrome`.
void main() {
  var count = 0;

  // Każdy test dostaje własną, pustą bazę.
  IndexedDbStore create() {
    count++;
    final database = BrowserDatabase('test-$count-${DateTime.now()}', [
      'plany',
      'historia',
    ]);
    return IndexedDbStore(database, 'plany');
  }

  group('wspólne wymagania', () => jsonStoreContract(create));

  test('magazyny jednej bazy nie mieszają danych', () async {
    final database = BrowserDatabase('wspolna-${DateTime.now()}', [
      'plany',
      'historia',
    ]);
    final plans = IndexedDbStore(database, 'plany');
    final history = IndexedDbStore(database, 'historia');
    await plans.write('a', 1);
    await history.write('a', 2);
    expect(await plans.readAll((json) => json), [1]);
    expect(await history.readAll((json) => json), [2]);
  });

  test('po zerwanym połączeniu otwiera bazę od nowa', () async {
    final database = BrowserDatabase('zerwana-${DateTime.now()}', ['plany']);
    final store = IndexedDbStore(database, 'plany');
    await store.write('a', 1);
    // Safari robi to samo z aplikacją, która długo leżała w tle.
    (await database.open()).close();
    await store.write('b', 2);
    (await database.open()).close();
    expect(await store.readAll((json) => json), [1, 2]);
    (await database.open()).close();
    await store.delete('a');
    expect(await store.readAll((json) => json), [2]);
  });

  test('zapisy równoległe z zerwaniem połączenia nie przepadają', () async {
    final database = BrowserDatabase('rownolegle-${DateTime.now()}', ['plany']);
    final store = IndexedDbStore(database, 'plany');
    (await database.open()).close();
    await Future.wait([for (var i = 0; i < 10; i++) store.write('$i', i)]);
    expect(await store.readAll((json) => json), hasLength(10));
  });

  test('baza sprzed 0.3.3 dostaje podopiecznych i zachowuje dane', () async {
    final name = 'stara-${DateTime.now()}';
    const before = ['plany', 'historia', 'trening-w-toku', 'wyglad'];
    final old = BrowserDatabase(name, before, version: 1);
    await IndexedDbStore(old, 'plany').write('plan', {'nazwa': 'Nogi'});

    // Nowa wersja w drugiej karcie, gdy stara jest jeszcze otwarta.
    final updated = BrowserDatabase(name, AppStores.names);
    final clients = IndexedDbStore(updated, AppStores.clientsName);
    expect(await clients.readAll((json) => json), isEmpty);
    await clients.write('anna', {'imie': 'Anna'});
    expect(await clients.readAll((json) => json), hasLength(1));
    final plans = IndexedDbStore(updated, AppStores.plansName);
    expect(await plans.readAll((json) => json), [
      {'nazwa': 'Nogi'},
    ]);
  });

  test('dane zostają po ponownym otwarciu bazy, jak po odświeżeniu', () async {
    final name = 'trwala-${DateTime.now()}';
    await IndexedDbStore(
      BrowserDatabase(name, ['plany']),
      'plany',
    ).write('plan', {'nazwa': 'Nogi'});
    final reopened = IndexedDbStore(BrowserDatabase(name, ['plany']), 'plany');
    expect(await reopened.readAll((json) => json), [
      {'nazwa': 'Nogi'},
    ]);
  });
}
