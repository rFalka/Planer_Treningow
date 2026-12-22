import 'dart:convert';

import 'package:web/web.dart' as web;

import '../domain/errors.dart';
import '../domain/language.dart';
import 'json_store.dart';

/// Prosta pamięć przeglądarki (localStorage). Mieści mało, ale nie wymaga
/// połączenia z bazą, więc działa także wtedy, gdy Safari je zerwie.
class LocalStorageStore implements JsonStore {
  const LocalStorageStore(this.prefix);

  /// Początek klucza, wspólny dla obiektów tego miejsca zapisu.
  final String prefix;

  String _key(String name) => '$prefix/$name';

  @override
  Future<List<T>> readAll<T>(
    T Function(Object? json) decode, {
    void Function(DamagedEntry entry)? onDamaged,
  }) async {
    final storage = web.window.localStorage;
    final start = _key('');
    final keys = [
      for (var i = 0; i < storage.length; i++) ?storage.key(i),
    ].where((key) => key.startsWith(start)).toList()..sort();
    final values = <T>[];
    for (final key in keys) {
      try {
        values.add(decodeEntry(key, storage.getItem(key)!, decode));
      } on StorageException catch (error) {
        if (onDamaged == null) rethrow;
        onDamaged(DamagedEntry(key.substring(start.length), error));
      }
    }
    return values;
  }

  @override
  Future<void> write(String name, Object? json) async {
    final text = jsonEncode(json);
    try {
      web.window.localStorage.setItem(_key(name), text);
    } catch (error) {
      throw StorageException(
        tr('Nie udało się zapisać danych.', 'Could not save the data.'),
        cause: error,
      );
    }
  }

  @override
  Future<void> delete(String name) async =>
      web.window.localStorage.removeItem(_key(name));
}
