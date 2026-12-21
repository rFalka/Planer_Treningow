import '../domain/app_settings.dart';
import 'json_fields.dart';
import 'json_file_store.dart';

/// Zapamiętane ustawienia aplikacji.
abstract interface class SettingsRepository {
  Future<AppSettings> load();
  Future<void> save(AppSettings settings);
}

/// Ustawienia zapisane na dysku urządzenia.
///
/// Plik nazywa się „wyglad”, bo w wersji 0.1.4 zapisywał się w nim tylko
/// wygląd. Dzięki temu po aktualizacji wybrane kolory zostają.
class FileSettingsRepository implements SettingsRepository {
  const FileSettingsRepository(this._store);

  final JsonFileStore _store;

  @override
  Future<AppSettings> load() async {
    final saved = await _store.readAll(settingsFromJson);
    return saved.firstOrNull ?? const AppSettings();
  }

  @override
  Future<void> save(AppSettings settings) =>
      _store.write('wyglad', settingsToJson(settings));
}

Map<String, Object?> settingsToJson(AppSettings settings) => {
  'style': ?settings.style?.name,
  'actions': settings.actions.name,
  'timer': settings.timer.name,
  'keepScreenOn': settings.keepScreenOn,
  if (settings.authorName.isNotEmpty) 'authorName': settings.authorName,
  'estimateMethod': settings.estimateMethod.name,
  'reserveCorrection': settings.reserveCorrection,
  'suggestsWeights': settings.suggestsWeights,
  'correctsSets': settings.correctsSets,
  'showsSignals': settings.showsSignals,
  'lighterWeekFrom': ?settings.lighterWeekFrom?.toUtc().toIso8601String(),
};

/// Nieznana nazwa, np. z nowszej wersji aplikacji, oznacza wartość domyślną.
AppSettings settingsFromJson(Object? json) {
  final fields = JsonFields.of(json);
  const standard = AppSettings();
  AccentColor color(String key, AccentColor standard) =>
      AccentColor.values.asNameMap()[fields.optionalText(key)] ?? standard;
  return AppSettings(
    style: AppStyle.values.asNameMap()[fields.optionalText('style')],
    actions: color('actions', standard.actions),
    timer: color('timer', standard.timer),
    keepScreenOn: fields.optionalFlag('keepScreenOn') ?? standard.keepScreenOn,
    authorName: fields.optionalText('authorName') ?? standard.authorName,
    estimateMethod:
        EstimateMethod.values.asNameMap()[fields.optionalText(
          'estimateMethod',
        )] ??
        standard.estimateMethod,
    suggestsWeights:
        fields.optionalFlag('suggestsWeights') ?? standard.suggestsWeights,
    correctsSets: fields.optionalFlag('correctsSets') ?? standard.correctsSets,
    showsSignals: fields.optionalFlag('showsSignals') ?? standard.showsSignals,
    lighterWeekFrom: switch (fields.optionalText('lighterWeekFrom')) {
      final text? => DateTime.tryParse(text)?.toLocal(),
      null => null,
    },
  ).withReserveCorrection(
    fields.optionalDecimal('reserveCorrection') ?? standard.reserveCorrection,
  );
}
