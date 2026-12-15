import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/data/json_file_store.dart';
import 'package:planer_treningow/domain/errors.dart';

void main() {
  late Directory directory;
  late JsonFileStore store;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('magazyn_');
    addTearDown(() => directory.deleteSync(recursive: true));
    store = JsonFileStore(() async => directory);
  });

  Future<List<Object?>> readAll() => store.readAll((json) => json);

  test('szybkie zapisy tego samego pliku kończą się ostatnią wersją', () async {
    // Bez czekania, tak jak przy szybkim przestawianiu ćwiczeń w kreatorze.
    final writes = [for (var i = 0; i < 30; i++) store.write('plan', i)];
    expect(await readAll(), [29]);
    await Future.wait(writes);
    expect(directory.listSync(), hasLength(1));
  });

  test('nieudany zapis nie blokuje następnych', () async {
    final failed = store.write('brak/katalogu', 1);
    final next = store.write('plan', 2);
    await expectLater(failed, throwsA(isA<StorageException>()));
    await next;
    expect(await readAll(), [2]);
  });
}
