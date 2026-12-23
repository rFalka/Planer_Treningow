import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import '../domain/errors.dart';
import '../domain/language.dart';
import 'json_store.dart';

/// Baza IndexedDB przeglądarki, wspólna dla wszystkich [IndexedDbStore].
///
/// Każde miejsce zapisu aplikacji (plany, historia…) jest w niej osobnym
/// magazynem obiektów, tak jak na Androidzie osobnym katalogiem.
class BrowserDatabase {
  BrowserDatabase(this.name, this.storeNames, {this.version = 2});

  final String name;
  final List<String> storeNames;

  /// Wersja bazy. Przeglądarka tworzy magazyny tylko przy zmianie wersji,
  /// więc nowy magazyn w [storeNames] wymaga podniesienia domyślnej liczby.
  /// Wersja 2 z aplikacji 0.3.3 dodała podopiecznych.
  final int version;

  /// Ile czekać na bazę. Zwykle odpowiada w milisekundach, a po zerwaniu
  /// połączenia może nie odpowiedzieć wcale.
  static const patience = Duration(seconds: 10);

  static StorageException get _noAccess => StorageException(
    tr(
      'Przeglądarka nie daje dostępu do zapisanych danych. '
          'Zamknij Planer i otwórz go ponownie.',
      'The browser does not give access to the saved data. '
          'Close Planer and open it again.',
    ),
  );

  Future<web.IDBDatabase>? _opening;

  /// Otwarte połączenie; `null` przed otwarciem i po zerwaniu.
  web.IDBDatabase? _connection;

  /// Baza otwiera się raz, przy pierwszym odczycie albo zapisie.
  Future<web.IDBDatabase> open() => _opening ??= _open().timeout(
    patience,
    onTimeout: () {
      _opening = null;
      throw _noAccess;
    },
  );

  /// Zapomina połączenie, które przestało działać. Safari na iPhonie zrywa je
  /// czasem, gdy aplikacja długo leży w tle, i samo go nie odnawia.
  void forget(web.IDBDatabase lost) {
    // Zamknięcie już zamkniętej bazy nic nie robi.
    lost.close();
    // Równoległy zapis mógł już otworzyć nowe połączenie.
    if (_connection != lost) return;
    _connection = null;
    _opening = null;
  }

  Future<web.IDBDatabase> _open() {
    final opened = Completer<web.IDBDatabase>();
    final web.IDBOpenDBRequest request;
    try {
      request = web.window.indexedDB.open(name, version);
    } catch (error) {
      // Np. przeglądarka z całkiem wyłączonym zapisem danych.
      throw StorageException(_noAccess.message, cause: error);
    }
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
      database.onversionchange = ((web.Event _) => forget(database)).toJS;
      // Przeglądarka sama zerwała połączenie, np. po wyczyszczeniu danych.
      database.onclose = ((web.Event _) => forget(database)).toJS;
      _connection = database;
      opened.complete(database);
    }.toJS;
    request.onerror = (web.Event event) {
      event.preventDefault();
      _opening = null;
      opened.completeError(
        StorageException(_noAccess.message, cause: request.error),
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
  Future<List<T>> readAll<T>(
    T Function(Object? json) decode, {
    void Function(DamagedEntry entry)? onDamaged,
  }) async {
    final entries = await _run(
      tr(
        'Nie udało się odczytać zapisanych danych.',
        'Could not read the saved data.',
      ),
      'readonly',
      (transaction) async {
        final store = transaction.objectStore(_storeName);
        // Oba zapytania w jednej transakcji, więc klucze i wartości idą
        // w tej samej kolejności.
        final keysRequest = store.getAllKeys();
        final valuesRequest = store.getAll();
        final keys = (await _result(keysRequest))! as JSArray<JSString>;
        final values = (await _result(valuesRequest))! as JSArray<JSString>;
        return [
          for (final (index, value) in values.toDart.indexed)
            (name: keys.toDart[index].toDart, text: value.toDart),
        ];
      },
    );
    final decoded = <T>[];
    for (final (:name, :text) in entries) {
      try {
        decoded.add(decodeEntry('$_storeName/$name', text, decode));
      } on StorageException catch (error) {
        if (onDamaged == null) rethrow;
        onDamaged(DamagedEntry(name, error));
      }
    }
    return decoded;
  }

  @override
  Future<void> write(String name, Object? json) {
    final text = jsonEncode(json);
    return _run(
      tr('Nie udało się zapisać danych.', 'Could not save the data.'),
      'readwrite',
      (transaction) {
        transaction.objectStore(_storeName).put(text.toJS, name.toJS);
        return _completion(transaction);
      },
    );
  }

  @override
  Future<void> delete(String name) => _run(
    tr('Nie udało się usunąć danych.', 'Could not delete the data.'),
    'readwrite',
    (transaction) {
      transaction.objectStore(_storeName).delete(name.toJS);
      return _completion(transaction);
    },
  );

  /// Wykonuje [action] w transakcji. Gdy się nie uda, otwiera bazę od nowa
  /// i próbuje drugi raz: połączenie mogło zostać zerwane w tle. Zapis tego
  /// samego obiektu po raz drugi niczego nie psuje.
  Future<T> _run<T>(
    String failureMessage,
    String mode,
    Future<T> Function(web.IDBTransaction transaction) action,
  ) async {
    Future<T> attempt(web.IDBDatabase database) => action(
      // „strict”: zapis kończy się dopiero po zapisaniu na dysk, więc
      // seria zapisana tuż przed zamknięciem karty nie przepada.
      database.transaction(
        _storeName.toJS,
        mode,
        web.IDBTransactionOptions(durability: 'strict'),
      ),
    ).timeout(BrowserDatabase.patience);
    final database = await _database.open();
    try {
      return await attempt(database);
    } catch (_) {
      _database.forget(database);
    }
    final reopened = await _database.open();
    try {
      return await attempt(reopened);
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
      done.completeError(request.error ?? tr('błąd odczytu', 'read error'));
    }.toJS;
    return done.future;
  }

  static Future<void> _completion(web.IDBTransaction transaction) {
    final done = Completer<void>();
    void fail(web.Event _) {
      if (!done.isCompleted) {
        done.completeError(
          transaction.error ??
              tr('transakcja przerwana', 'transaction aborted'),
        );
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
