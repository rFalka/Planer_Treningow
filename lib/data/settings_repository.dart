import '../domain/app_settings.dart';
import '../domain/errors.dart';
import '../domain/intensity_targets.dart';
import '../domain/language.dart';
import '../domain/recording/workout_scheme.dart';
import '../domain/result_sharing.dart';
import '../domain/stair_machine.dart';
import 'endurance_json.dart';
import 'heart_rate_json.dart';
import 'json_fields.dart';
import 'json_store.dart';
import 'results_json.dart';

/// Zapamiętane ustawienia aplikacji.
abstract interface class SettingsRepository {
  Future<AppSettings> load();
  Future<void> save(AppSettings settings);
}

/// Ustawienia zapisane w [JsonStore].
///
/// Wpis nazywa się „wyglad”, bo w wersji 0.1.4 zapisywał się w nim tylko
/// wygląd. Dzięki temu po aktualizacji wybrane kolory zostają.
class StoredSettingsRepository implements SettingsRepository {
  const StoredSettingsRepository(this._store);

  final JsonStore _store;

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
  if (settings.preparations.isNotEmpty)
    'preparationSeconds': {
      for (final entry in settings.preparations.entries)
        entry.key: entry.value.inSeconds,
    },
  if (settings.missingPlates.isNotEmpty)
    'missingPlates': settings.missingPlates.toList(),
  'language': ?settings.language?.code,
  if (settings.showsClients) 'showsClients': true,
  if (settings.resultSharing != const ResultSharing.none())
    'resultSharing': resultSharingToJson(settings.resultSharing),
  if (settings.heartRateZones case final zones?)
    'heartRate': zonesToJson(zones),
  'thresholdPower': ?settings.thresholdPower,
  'stairMachine': ?settings.stairMachine?.name,
  if (settings.schemes.isNotEmpty)
    'schemes': [
      for (final scheme in settings.schemes)
        {'name': scheme.name, ...protocolToJson(scheme.protocol)},
    ],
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
    preparations: {
      if (fields.optionalObject('preparationSeconds') case final saved?)
        for (final name in saved.keys)
          name: Duration(
            seconds: saved
                .number(name)
                .clamp(0, AppSettings.maxPreparation.inSeconds),
          ),
    },
    missingPlates: {
      for (final plate in fields.list<num>('missingPlates')) plate.toDouble(),
    },
    language: Language.values
        .where((language) => language.code == fields.optionalText('language'))
        .firstOrNull,
    showsClients: fields.optionalFlag('showsClients') ?? standard.showsClients,
    resultSharing: switch (fields.optionalObject('resultSharing')) {
      final saved? => resultSharingFromFields(saved),
      null => standard.resultSharing,
    },
    heartRateZones: zonesFrom(fields.optionalObject('heartRate')),
    thresholdPower: fields
        .optionalNumber('thresholdPower')
        ?.clamp(IntensityTargets.minPower, IntensityTargets.maxPower),
    stairMachine: StairMachine.values
        .asNameMap()[fields.optionalText('stairMachine')],
    schemes: [
      for (final saved in fields.objects('schemes')) ?_schemeFrom(saved),
    ],
  ).withReserveCorrection(
    fields.optionalDecimal('reserveCorrection') ?? standard.reserveCorrection,
  );
}

/// `null` dla schematu z nowszej wersji aplikacji, którego ta nie rozumie.
/// Reszta ustawień ma się wczytać mimo to.
WorkoutScheme? _schemeFrom(JsonFields fields) {
  try {
    return WorkoutScheme(fields.text('name'), protocolFrom(fields));
  } on AppException {
    return null;
  }
}
