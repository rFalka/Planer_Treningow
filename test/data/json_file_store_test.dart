@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/data/json_file_store.dart';
import 'package:planer_treningow/data/json_store.dart';
import 'package:planer_treningow/domain/errors.dart';

import 'json_store_contract.dart';

void main() {
  late Directory directory;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('magazyn_');
    addTearDown(() => directory.deleteSync(recursive: true));
  });

  JsonFileStore create() => JsonFileStore(() async => directory);

  group('wspólne wymagania', () => jsonStoreContract(create));

  test('każdy obiekt to jeden plik, bez plików tymczasowych', () async {
    final store = create();
    await Future.wait([for (var i = 0; i < 30; i++) store.write('plan', i)]);
    expect(directory.listSync(), hasLength(1));
  });

  test('plik z przypadkowymi bajtami to jeden uszkodzony wpis', () async {
    final store = create();
    await store.write('plan', 1);
    File('${directory.path}/zly.json').writeAsBytesSync([0xff, 0x00, 0xfe]);
    expect(await store.readSound((json) => json), [1]);
    expect((await store.findDamaged((json) => json)).single.name, 'zly');
  });

  test('nieudany zapis nie blokuje następnych', () async {
    final store = create();
    final failed = store.write('brak/katalogu', 1);
    final next = store.write('plan', 2);
    await expectLater(failed, throwsA(isA<StorageException>()));
    await next;
    expect(await store.readAll((json) => json), [2]);
  });
}
