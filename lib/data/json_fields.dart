import '../domain/errors.dart';
import '../domain/language.dart';

/// Odczyt pól z obiektu JSON z kontrolą typów.
///
/// Zamienia niezrozumiałe błędy rzutowania na [StorageException], który
/// mówi, którego pola brakuje.
class JsonFields {
  const JsonFields(this._json);

  factory JsonFields.of(Object? json) => switch (json) {
    final Map<String, Object?> map => JsonFields(map),
    _ => throw StorageException(
      tr(
        'Plik nie zawiera obiektu JSON.',
        'The file does not contain a JSON object.',
      ),
    ),
  };

  final Map<String, Object?> _json;

  /// Klucze obiektu, np. numery kroków w mapie.
  Iterable<String> get keys => _json.keys;

  /// Czy pole jest w obiekcie, choćby puste.
  bool has(String key) => _json.containsKey(key);

  String text(String key) => _required(key, optionalText(key));
  int number(String key) => _required(key, optionalNumber(key));
  double decimal(String key) => _required(key, optionalDecimal(key));

  String? optionalText(String key) => _typed<String>(key);
  int? optionalNumber(String key) => _typed<int>(key);
  bool flag(String key) => optionalFlag(key) ?? false;
  bool? optionalFlag(String key) => _typed<bool>(key);

  /// Data zapisana jako tekst ISO 8601, zwracana w czasie lokalnym.
  DateTime dateTime(String key) {
    final value = DateTime.tryParse(text(key));
    if (value == null) {
      throw StorageException(
        tr('Pole „$key” nie jest datą.', 'The field “$key” is not a date.'),
      );
    }
    return value.toLocal();
  }

  /// JSON zapisuje 60.0 jako 60, więc ciężar może przyjść jako int.
  double? optionalDecimal(String key) => _typed<num>(key)?.toDouble();

  /// Lista prostych wartości; brak pola oznacza pustą listę.
  List<T> list<T extends Object>(String key) {
    final values = _typed<List<Object?>>(key) ?? const [];
    return [
      for (final value in values)
        if (value is T) value else throw _wrongType(key),
    ];
  }

  /// Zagnieżdżony obiekt, który musi być w pliku.
  JsonFields object(String key) =>
      JsonFields(_required(key, _typed<Map<String, Object?>>(key)));

  /// Zagnieżdżony obiekt, którego może nie być; `null`, gdy go brak.
  JsonFields? optionalObject(String key) =>
      switch (_typed<Map<String, Object?>>(key)) {
        final map? => JsonFields(map),
        null => null,
      };

  /// Lista zagnieżdżonych obiektów; brak pola oznacza pustą listę.
  List<JsonFields> objects(String key) => [
    for (final map in list<Map<String, Object?>>(key)) JsonFields(map),
  ];

  T? _typed<T extends Object>(String key) {
    final value = _json[key];
    if (value == null || value is T) return value as T?;
    throw _wrongType(key);
  }

  T _required<T extends Object>(String key, T? value) =>
      value ??
      (throw StorageException(
        tr('Brakuje pola „$key”.', 'The field “$key” is missing.'),
      ));

  StorageException _wrongType(String key) => StorageException(
    tr(
      'Pole „$key” ma nieprawidłowy typ.',
      'The field “$key” has the wrong type.',
    ),
  );
}
