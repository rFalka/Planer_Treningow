import '../domain/errors.dart';
import 'json_store.dart';

/// Miejsce zapisu z zapasem: gdy główne zawiedzie, obiekt trafia do
/// zapasowego i stamtąd wraca przy następnym otwarciu aplikacji.
///
/// Chroni trening w toku. Każda zapisana seria musi przetrwać, nawet gdy
/// przeglądarka straciła połączenie z bazą i trzeba otworzyć aplikację od
/// nowa. Oba miejsca muszą dotyczyć tych samych obiektów, a obiekt w zapasie
/// jest zawsze nowszy, bo udany zapis do głównego go stamtąd usuwa.
class SpareStore implements JsonStore {
  const SpareStore(this._main, {required this._spare});

  final JsonStore _main;
  final JsonStore _spare;

  @override
  Future<List<T>> readAll<T>(
    T Function(Object? json) decode, {
    void Function(DamagedEntry entry)? onDamaged,
  }) async {
    final rescued = await _spare.readSound(decode);
    return rescued.isNotEmpty
        ? rescued
        : _main.readAll(decode, onDamaged: onDamaged);
  }

  @override
  Future<void> write(String name, Object? json) async {
    try {
      await _main.write(name, json);
    } on StorageException {
      return _spare.write(name, json);
    }
    await _spare.delete(name);
  }

  @override
  Future<void> delete(String name) async {
    await _spare.delete(name);
    await _main.delete(name);
  }
}
