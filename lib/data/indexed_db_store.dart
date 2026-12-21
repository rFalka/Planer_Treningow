import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import '../domain/errors.dart';
import 'json_store.dart';

/// Baza IndexedDB przeglądarki, wspólna dla wszystkich [IndexedDbStore].
///
/// Każde miejsce zapisu aplikacji (plany, historia…) jest w niej osobnym
/// magazynem obiektów, tak jak na Androidzie osobnym katalogiem.
class BrowserDatabase {
  BrowserDatabase(this.name, this.storeNames);

  final String name;
  final List<String> storeNames;

  /// Wersja bazy. Przeglądarka tworzy magazyny tylko przy zmianie wersji,
  /// więc nowy magazyn w [storeNames] wymaga podniesienia tej liczby.
  static const version = 1;

  Future<web.IDBDatabase>? _opening;

  /// Baza otwiera się raz, przy pierwszym odczycie albo zapisie.
  Future<web.IDBDatabase> open() => _opening ??= _open();

  Future<web.IDBDatabase> _open() {
    final opened = Completer<web.IDBDatabase>();
    final request = web.window.indexedDB.open(name, version);
    request.onupgradeneeded = (web.Event _) {
      final database = request.result! as web.IDBDatabase;
      for (final store in storeNames) {
        if (!database.objectStoreNames.contains(store)) {
          database.createObjectStore(store);
        }
      }
    }.toJS;
    request.onsuccess = (web.Event _) {
      final database = request.result! as web.IDBDatabase;
      // Karta z nowszą wersją aplikacji chce zmienić bazę: ta karta ją oddaje
      // i przy następnym odczycie otworzy na nowo.
      database.onversionchange = (web.Event _) {
        database.close();
        _opening = null;
      }.toJS;
      opened.complete(database);
    }.toJS;
    request.onerror = (web.Event event) {
      event.preventDefault();
      _opening = null;
      opened.completeError(
        StorageException(
          'Przeglądarka nie pozwoliła otworzyć zapisanych danych.',
          cause: request.error,
        ),
      );
    }.toJS;
    return opened.future;
  }
}

/// Jeden magazyn obiektów w [BrowserDatabase]: zapis aplikacji w przeglądarce.
///
/// Obiekty leżą jako tekst JSON, ten sam co w plikach na Androidzie, więc
/// kopia zapasowa i kod planu wyglądają w obu wersjach tak samo.
class IndexedDbStore implements JsonStore {
  IndexedDbStore(this._database, this._storeName);

  final BrowserDatabase _database;
  final String _storeName;

  @override
  Future<List<T>> readAll<T>(T Function(Object? json) decode) =>
      _guard('Nie udało się odczytać zapisanych danych.', () async {
        final store = (await _transaction('readonly')).objectStore(_storeName);
        // Oba zapytania w jednej transakcji, więc klucze i wartości idą
        // w tej samej kolejności.
        final keysRequest = store.getAllKeys();
        final valuesRequest = store.getAll();
        final keys = (await _result(keysRequest))! as JSArray<JSString>;
        final values = (await _result(valuesRequest))! as JSArray<JSString>;
        return [
          for (final (index, value) in values.toDart.indexed)
            _decode(keys.toDart[index].toDart, value.toDart, decode),
        ];
      });

  @override
  Future<void> write(String name, Object? json) =>
      _guard('Nie udało się zapisać danych.', () async {
        final text = jsonEncode(json);
        final transaction = await _transaction('readwrite');
        transaction.objectStore(_storeName).put(text.toJS, name.toJS);
        await _completion(transaction);
      });

  @override
  Future<void> delete(String name) =>
      _guard('Nie udało się usunąć danych.', () async {
        final transaction = await _transaction('readwrite');
        transaction.objectStore(_storeName).delete(name.toJS);
        await _completion(transaction);
      });

  Future<web.IDBTransaction> _transaction(String mode) async {
    final database = await _database.open();
    // „strict”: zapis kończy się dopiero po zapisaniu na dysk, więc
    // seria zapisana tuż przed zamknięciem karty nie przepada.
    return database.transaction(
      _storeName.toJS,
      mode,
      web.IDBTransactionOptions(durability: 'strict'),
    );
  }

  T _decode<T>(String key, String text, T Function(Object? json) decode) {
    try {
      return decode(jsonDecode(text));
    } on FormatException catch (error) {
      throw StorageException(
        'Wpis jest uszkodzony: $_storeName/$key',
        cause: error,
      );
    } on AppException catch (error) {
      throw StorageException(
        'Wpis $_storeName/$key: ${error.message}',
        cause: error,
      );
    }
  }

  /// Błędy przeglądarki zamienia na komunikat, który da się pokazać.
  static Future<T> _guard<T>(
    String failureMessage,
    Future<T> Function() action,
  ) async {
    try {
      return await action();
    } on AppException {
      rethrow;
    } catch (error) {
      throw StorageException(failureMessage, cause: error);
    }
  }

  static Future<JSAny?> _result(web.IDBRequest request) {
    final done = Completer<JSAny?>();
    request.onsuccess = (web.Event _) {
      done.complete(request.result);
    }.toJS;
    request.onerror = (web.Event event) {
      event.preventDefault();
      done.completeError(request.error ?? 'błąd odczytu');
    }.toJS;
    return done.future;
  }

  static Future<void> _completion(web.IDBTransaction transaction) {
    final done = Completer<void>();
    void fail(web.Event _) {
      if (!done.isCompleted) {
        done.completeError(transaction.error ?? 'transakcja przerwana');
      }
    }

    transaction.oncomplete = (web.Event _) {
      if (!done.isCompleted) done.complete();
    }.toJS;
    transaction.onerror = fail.toJS;
    transaction.onabort = fail.toJS;
    return done.future;
  }
}

/// Prosi przeglądarkę, żeby nie usuwała danych aplikacji, gdy brakuje
/// miejsca albo gdy strona długo nie jest używana. `true`, gdy się zgodziła.
///
/// Safari i Chrome decydują same, bez pytania; Firefox pyta użytkownika.
Future<bool> askToKeepData() async {
  try {
    return (await web.window.navigator.storage.persist().toDart).toDart;
  } catch (_) {
    // Starsza przeglądarka bez tej funkcji: dane i tak się zapisują.
    return false;
  }
}
