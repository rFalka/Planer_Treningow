import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/data/json_store.dart';
import 'package:planer_treningow/domain/errors.dart';

/// Te same wymagania dla każdego [JsonStore]: plików na dysku i bazy
/// przeglądarki. [create] daje nowe, puste miejsce zapisu.
void jsonStoreContract(JsonStore Function() create) {
  late JsonStore store;

  setUp(() => store = create());

  Future<List<Object?>> readAll() => store.readAll((json) => json);

  test('puste miejsce zapisu nie ma obiektów', () async {
    expect(await readAll(), isEmpty);
  });

  test('zapisany obiekt wraca w tej samej postaci', () async {
    await store.write('plan', {
      'nazwa': 'Góra ciała – żółw',
      'serie': [1, 2.5, null],
      'zrobione': true,
    });
    expect(await readAll(), [
      {
        'nazwa': 'Góra ciała – żółw',
        'serie': [1, 2.5, null],
        'zrobione': true,
      },
    ]);
  });

  test('zapis pod tą samą nazwą zastępuje poprzedni', () async {
    await store.write('plan', 1);
    await store.write('plan', 2);
    await store.write('inny', 3);
    expect(await readAll(), unorderedEquals([2, 3]));
  });

  test('szybkie zapisy tej samej nazwy kończą się ostatnią wersją', () async {
    // Bez czekania, tak jak przy szybkim przestawianiu ćwiczeń w kreatorze.
    final writes = [for (var i = 0; i < 30; i++) store.write('plan', i)];
    await Future.wait(writes);
    expect(await readAll(), [29]);
  });

  test(
    'usunięcie zostawia pozostałe, a brak obiektu nie jest błędem',
    () async {
      await store.write('a', 1);
      await store.write('b', 2);
      await store.delete('a');
      await store.delete('nie-ma');
      expect(await readAll(), [2]);
    },
  );

  group('uszkodzony wpis', () {
    int onlyNumbers(Object? json) =>
        json is int ? json : throw const ValidationException('To nie liczba.');

    setUp(() async {
      await store.write('a', 1);
      await store.write('b', 'zły');
      await store.write('c', 3);
    });

    test('jest błędem odczytu, gdy nikt o nim nie słucha', () async {
      await expectLater(
        store.readAll(onlyNumbers),
        throwsA(isA<StorageException>()),
      );
    });

    test('nie blokuje pozostałych i podaje swoją nazwę', () async {
      final damaged = <DamagedEntry>[];
      final sound = await store.readAll(onlyNumbers, onDamaged: damaged.add);
      expect(sound, unorderedEquals([1, 3]));
      expect(damaged.single.name, 'b');
      expect(damaged.single.error.message, contains('To nie liczba.'));
    });

    test('da się usunąć pod nazwą ze zgłoszenia', () async {
      final damaged = await store.findDamaged(onlyNumbers);
      await store.delete(damaged.single.name);
      expect(await store.findDamaged(onlyNumbers), isEmpty);
      expect(await store.readSound(onlyNumbers), unorderedEquals([1, 3]));
    });
  });
}
