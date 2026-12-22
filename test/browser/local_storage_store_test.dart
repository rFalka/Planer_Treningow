@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/data/local_storage_store.dart';

import '../data/json_store_contract.dart';

void main() {
  var count = 0;

  group(
    'wspólne wymagania',
    () => jsonStoreContract(
      () => LocalStorageStore('test-${count++}-${DateTime.now()}'),
    ),
  );

  test('miejsca zapisu o różnych początkach klucza się nie mieszają', () async {
    final start = 'start-${DateTime.now()}';
    final one = LocalStorageStore('$start/a');
    final other = LocalStorageStore('$start/b');
    await one.write('x', 1);
    await other.write('x', 2);
    expect(await one.readAll((json) => json), [1]);
  });
}
