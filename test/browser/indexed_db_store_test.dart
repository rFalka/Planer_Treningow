@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';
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
