import 'dart:convert';
import 'dart:io';

import '../domain/errors.dart';
import '../domain/language.dart';
import 'json_store.dart';

/// Katalog z plikami JSON, po jednym na zapisany obiekt. Tak zapisują dane
/// Android i Windows; przeglądarka ma `IndexedDbStore`.
///
/// Osobne pliki sprawiają, że zapis jednego obiektu nie dotyka pozostałych,
/// więc przerwany zapis nie może ich uszkodzić.
class JsonFileStore implements JsonStore {
  JsonFileStore(this._openDirectory);

  /// Katalog podaje się jako funkcję, bo system udostępnia go asynchronicznie.
  final Future<Directory> Function() _openDirectory;

  /// Ostatnia operacja. Następne czekają na jej koniec, żeby dwa szybkie
  /// zapisy tego samego pliku nie weszły sobie w drogę.
  Future<void> _last = Future.value();

  static const _extension = '.json';

  @override
  Future<List<T>> readAll<T>(
    T Function(Object? json) decode, {
    void Function(DamagedEntry entry)? onDamaged,
  }) => _enqueue(
    tr(
      'Nie udało się odczytać zapisanych danych.',
      'Could not read the saved data.',
    ),
    () async {
      final directory = await _openDirectory();
      if (!directory.existsSync()) return [];
      final files = await directory
          .list()
          .where((entry) => entry is File && entry.path.endsWith(_extension))
          .cast<File>()
          .toList();
      final values = <T>[];
      for (final file in files) {
        try {
          values.add(await _read(file, decode));
        } on StorageException catch (error) {
          if (onDamaged == null) rethrow;
          onDamaged(DamagedEntry(_nameOf(file), error));
        }
      }
      return values;
    },
  );

  @override
  Future<void> write(String name, Object? json) => _enqueue(
    tr('Nie udało się zapisać danych.', 'Could not save the data.'),
    () async {
      final directory = await _openDirectory();
      await directory.create(recursive: true);
      final path = '${directory.path}/$name$_extension';
      // Najpierw plik tymczasowy, potem zmiana nazwy: w katalogu nigdy nie
      // pojawi się plik zapisany do połowy.
      final temporary = File('$path.tmp');
      await temporary.writeAsString(jsonEncode(json), flush: true);
      await temporary.rename(path);
    },
  );

  @override
  Future<void> delete(String name) => _enqueue(
    tr('Nie udało się usunąć danych.', 'Could not delete the data.'),
    () async {
      final directory = await _openDirectory();
      final file = File('${directory.path}/$name$_extension');
      if (file.existsSync()) await file.delete();
    },
  );

  Future<T> _enqueue<T>(String failureMessage, Future<T> Function() action) {
    final result = _last.then((_) async {
      try {
        return await action();
      } on FileSystemException catch (error) {
        throw StorageException(failureMessage, cause: error);
      }
    });
    // Nieudana operacja nie może zablokować następnych.
    _last = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  static String _nameOf(File file) {
    final fileName = file.uri.pathSegments.last;
    return fileName.substring(0, fileName.length - _extension.length);
  }

  Future<T> _read<T>(File file, T Function(Object? json) decode) async {
    try {
      // Złe bajty zgłasza utf8 jako FormatException, a `readAsString` jako
      // błąd dysku, który zablokowałby odczyt pozostałych plików.
      return decode(jsonDecode(utf8.decode(await file.readAsBytes())));
    } on FormatException catch (error) {
      throw StorageException(
        tr(
          'Plik jest uszkodzony: ${file.path}',
          'The file is damaged: ${file.path}',
        ),
        cause: error,
      );
    } on AppException catch (error) {
      throw StorageException(
        tr(
          'Plik ${file.path}: ${error.message}',
          'File ${file.path}: ${error.message}',
        ),
        cause: error,
      );
    }
  }
}
