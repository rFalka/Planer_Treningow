import 'dart:convert';

import '../domain/errors.dart';
import '../domain/language.dart';

/// Zapisany wpis, którego nie da się odczytać, np. po uszkodzeniu pliku.
class DamagedEntry {
  const DamagedEntry(this.name, this.error);

  /// Nazwa wpisu, pod którą można go usunąć przez [JsonStore.delete].
  final String name;
  final StorageException error;
}

/// Czyta obiekt z tekstu JSON wpisu [label] i każdy błąd zamienia na
/// [StorageException], który mówi, o który wpis chodzi.
T decodeEntry<T>(String label, String text, T Function(Object? json) decode) {
  try {
    return decode(jsonDecode(text));
  } on FormatException catch (error) {
    throw StorageException(
      tr('Wpis jest uszkodzony: $label', 'The entry is damaged: $label'),
      cause: error,
    );
  } on AppException catch (error) {
    throw StorageException(
      tr('Wpis $label: ${error.message}', 'Entry $label: ${error.message}'),
      cause: error,
    );
  }
}

/// Miejsce zapisu obiektów JSON, po jednym pod każdą nazwą.
///
/// Repozytoria planów, historii i ustawień znają tylko ten interfejs, więc
/// nie wiedzą, czy dane leżą w plikach na dysku, czy w bazie przeglądarki.
/// Nowe miejsce zapisu to nowa klasa, bez zmian w repozytoriach.
abstract interface class JsonStore {
  /// Wszystkie zapisane obiekty. [decode] zamienia JSON na obiekt.
  ///
  /// Uszkodzony wpis trafia do [onDamaged], a pozostałe wczytują się
  /// normalnie. Bez [onDamaged] kończy odczyt błędem [StorageException].
  Future<List<T>> readAll<T>(
    T Function(Object? json) decode, {
    void Function(DamagedEntry entry)? onDamaged,
  });

  /// Zapisuje obiekt pod [name], zastępując poprzedni o tej nazwie.
  Future<void> write(String name, Object? json);

  /// Usuwa obiekt. Brak obiektu nie jest błędem, bo cel i tak jest osiągnięty.
  Future<void> delete(String name);
}

/// Dane, w których pojedyncze wpisy mogą być uszkodzone. Repozytorium
/// pokazuje resztę, a o uszkodzonych mówi osobno, żeby nic nie znikało po
/// cichu.
abstract interface class DamageReport {
  /// Wpisy, których nie da się odczytać.
  Future<List<DamagedEntry>> loadDamaged();

  Future<void> deleteDamaged(DamagedEntry entry);
}

/// Odczyt [JsonStore] dla repozytoriów, które pomijają uszkodzone wpisy.
extension DamagedEntries on JsonStore {
  /// Wpisy, które da się odczytać.
  Future<List<T>> readSound<T>(T Function(Object? json) decode) =>
      readAll(decode, onDamaged: (_) {});

  /// Wpisy, których nie da się odczytać.
  Future<List<DamagedEntry>> findDamaged(
    Object? Function(Object? json) decode,
  ) async {
    final damaged = <DamagedEntry>[];
    await readAll(decode, onDamaged: damaged.add);
    return damaged;
  }
}
