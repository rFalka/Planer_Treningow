import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/data/json_store.dart';
import 'package:planer_treningow/data/spare_store.dart';
import 'package:planer_treningow/domain/errors.dart';

import 'json_store_contract.dart';

/// Pamięć, w której zapis i odczyt mogą przestać działać.
class _MemoryStore implements JsonStore {
  final Map<String, Object?> entries = {};
  bool isLost = false;

  void _check() {
    if (isLost) throw const StorageException('Połączenie zerwane.');
  }

  @override
  Future<List<T>> readAll<T>(
    T Function(Object? json) decode, {
    void Function(DamagedEntry entry)? onDamaged,
  }) async {
    _check();
    final values = <T>[];
    for (final MapEntry(key: name, value: json) in entries.entries) {
      try {
        values.add(decode(json));
      } on AppException catch (error) {
        final damage = StorageException(error.message);
        if (onDamaged == null) throw damage;
        onDamaged(DamagedEntry(name, damage));
      }
    }
    return values;
  }

  @override
  Future<void> write(String name, Object? json) async {
    _check();
    entries[name] = json;
  }

  @override
  Future<void> delete(String name) async {
    _check();
    entries.remove(name);
  }
}

void main() {
  group(
    'wspólne wymagania',
    () => jsonStoreContract(
      () => SpareStore(_MemoryStore(), spare: _MemoryStore()),
    ),
  );

  group('gdy główne miejsce zawiedzie', () {
    late _MemoryStore main;
    late _MemoryStore spare;
    late SpareStore store;

    setUp(() {
      main = _MemoryStore();
      spare = _MemoryStore();
      store = SpareStore(main, spare: spare);
    });

    Future<List<Object?>> readAll() => store.readAll((json) => json);

    test('seria trafia do zapasu i wraca po ponownym otwarciu', () async {
      await store.write('trening', 'seria 1');
      main.isLost = true;
      await store.write('trening', 'seria 2');
      expect(await readAll(), ['seria 2']);

      // Po otwarciu aplikacji baza znów działa, ale ma starszy zapis.
      main.isLost = false;
      expect(await readAll(), ['seria 2']);
    });

    test('następny udany zapis usuwa zapas', () async {
      main.isLost = true;
      await store.write('trening', 'seria 1');
      main.isLost = false;
      await store.write('trening', 'seria 2');
      expect(spare.entries, isEmpty);
      expect(await readAll(), ['seria 2']);
    });

    test('usunięcie sprząta oba miejsca', () async {
      main.isLost = true;
      await store.write('trening', 'seria 1');
      main.isLost = false;
      await store.delete('trening');
      expect(await readAll(), isEmpty);
    });

    test('błąd widać dopiero, gdy zawiodą oba', () async {
      main.isLost = true;
      spare.isLost = true;
      await expectLater(
        store.write('trening', 1),
        throwsA(isA<StorageException>()),
      );
    });
  });
}
