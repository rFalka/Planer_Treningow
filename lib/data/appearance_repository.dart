import '../domain/appearance.dart';
import 'json_fields.dart';
import 'json_file_store.dart';

/// Zapamiętany wygląd aplikacji.
abstract interface class AppearanceRepository {
  Future<Appearance> load();
  Future<void> save(Appearance appearance);
}

/// Wygląd zapisany na dysku urządzenia.
class FileAppearanceRepository implements AppearanceRepository {
  const FileAppearanceRepository(this._store);

  final JsonFileStore _store;

  @override
  Future<Appearance> load() async {
    final saved = await _store.readAll(appearanceFromJson);
    return saved.firstOrNull ?? const Appearance();
  }

  @override
  Future<void> save(Appearance appearance) =>
      _store.write('wyglad', appearanceToJson(appearance));
}

Map<String, Object?> appearanceToJson(Appearance appearance) => {
  'style': ?appearance.style?.name,
  'actions': appearance.actions.name,
  'timer': appearance.timer.name,
};

/// Nieznana nazwa, np. z nowszej wersji aplikacji, oznacza wartość domyślną.
Appearance appearanceFromJson(Object? json) {
  final fields = JsonFields.of(json);
  const standard = Appearance();
  AccentColor color(String key, AccentColor standard) =>
      AccentColor.values.asNameMap()[fields.optionalText(key)] ?? standard;
  return Appearance(
    style: AppStyle.values.asNameMap()[fields.optionalText('style')],
    actions: color('actions', standard.actions),
    timer: color('timer', standard.timer),
  );
}
