/// Miejsce zapisu obiektów JSON, po jednym pod każdą nazwą.
///
/// Repozytoria planów, historii i ustawień znają tylko ten interfejs, więc
/// nie wiedzą, czy dane leżą w plikach na dysku, czy w bazie przeglądarki.
/// Nowe miejsce zapisu to nowa klasa, bez zmian w repozytoriach.
abstract interface class JsonStore {
  /// Wszystkie zapisane obiekty. [decode] zamienia JSON na obiekt; jego
  /// błąd kończy się [StorageException] z nazwą uszkodzonego wpisu.
  Future<List<T>> readAll<T>(T Function(Object? json) decode);

  /// Zapisuje obiekt pod [name], zastępując poprzedni o tej nazwie.
  Future<void> write(String name, Object? json);

  /// Usuwa obiekt. Brak obiektu nie jest błędem, bo cel i tak jest osiągnięty.
  Future<void> delete(String name);
}
