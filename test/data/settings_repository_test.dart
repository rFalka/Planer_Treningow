import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/data/settings_repository.dart';
import 'package:planer_treningow/data/json_file_store.dart';
import 'package:planer_treningow/domain/app_settings.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/heart_rate_zones.dart';
import 'package:planer_treningow/domain/language.dart';
import 'package:planer_treningow/domain/protocol_notation.dart';
import 'package:planer_treningow/domain/recording/workout_scheme.dart';
import 'package:planer_treningow/domain/result_sharing.dart';
import 'package:planer_treningow/domain/skipped_workout.dart';
import 'package:planer_treningow/domain/stair_machine.dart';
import 'package:planer_treningow/domain/training_week.dart';

void main() {
  late Directory directory;
  late SettingsRepository repository;

  setUp(() {
    final temporary = Directory.systemTemp.createTempSync('wyglad_');
    addTearDown(() => temporary.deleteSync(recursive: true));
    directory = Directory('${temporary.path}/wyglad');
    repository = StoredSettingsRepository(JsonFileStore(() async => directory));
  });

  test('przed pierwszym wyborem wygląd jest domyślny', () async {
    expect(await repository.load(), const AppSettings());
  });

  test('pamięta ostatni wybór', () async {
    final chosen = AppSettings(
      style: AppStyle.sand,
      actions: AccentColor.violet,
      timer: AccentColor.mint,
      keepScreenOn: false,
      authorName: 'Jan Kubasiak',
      estimateMethod: EstimateMethod.experimental,
      reserveCorrection: 1.5,
      suggestsWeights: false,
      correctsSets: false,
      showsSignals: false,
      lighterWeekFrom: DateTime(2026, 12, 21, 10),
      preparations: const {
        'Plank': Duration.zero,
        'Iron Cross': Duration(seconds: 15),
      },
      missingPlates: {25, 1.25},
      language: Language.english,
      showsClients: true,
      heartRateZones: HeartRateZones(190, const [95, 120, 133, 152, 171]),
      thresholdPower: 235,
      stairMachine: StairMachine.technogymClimb,
      schemes: [
        WorkoutScheme('Schody', WorkoutScheme.common.first.protocol),
        WorkoutScheme('Bieg', parseProtocol('6 × 800 m Z4, 2 min Z1')),
      ],
      resultSharing: ResultSharing(
        senderId: 'telefon',
        includesBodyWeight: true,
        includesHeartRate: false,
        reminds: false,
        sent: {
          'plan-1': SentMark(
            week: TrainingWeek.of(DateTime(2026, 12, 14)),
            at: DateTime(2026, 12, 18, 19, 30, 5, 7),
            heartRatesAt: DateTime(2026, 12, 20, 9),
          ),
          'plan-2': SentMark(
            week: TrainingWeek.of(DateTime(2026, 12, 14)),
            at: DateTime(2026, 12, 16),
            isWhole: false,
          ),
        },
        reasons: [
          SkippedWorkout(
            week: TrainingWeek.of(DateTime(2026, 12, 14)),
            planId: 'plan-1',
            workoutName: 'Środa',
            reason: const SkipReason(SkipCause.other, 'Wyjazd'),
          ),
        ],
      ),
    );
    await repository.save(const AppSettings(style: AppStyle.black));
    await repository.save(chosen);
    expect(await repository.load(), chosen);

    await repository.save(chosen.withStyle(null));
    expect((await repository.load()).followsSystem, isTrue);
  });

  test('plik z wersji 0.1.4 nie ma ustawienia ekranu', () {
    expect(
      settingsFromJson({'actions': 'green', 'timer': 'blue'}),
      const AppSettings(actions: AccentColor.green),
    );
  });

  test('nieznana nazwa daje wartość domyślną', () {
    expect(
      settingsFromJson({'style': 'neon', 'actions': 'złoty', 'timer': 'red'}),
      const AppSettings(timer: AccentColor.red),
    );
  });

  test('plik sprzed wersji 0.2.0 daje model klasyczny i poprawkę +1', () {
    final settings = settingsFromJson({'actions': 'orange', 'timer': 'blue'});

    expect(settings.estimateMethod, EstimateMethod.classic);
    expect(settings.reserveCorrection, 1.0);
    expect(settings.suggestsWeights, isTrue);
    expect(settings.correctsSets, isTrue);
    expect(settings.showsSignals, isTrue);
    expect(settings.lighterWeekFrom, isNull);
  });

  test('poprawka spoza zakresu wraca do granicy', () {
    final settings = settingsFromJson({
      'actions': 'orange',
      'timer': 'blue',
      'estimateMethod': 'experimental',
      'reserveCorrection': 7,
    });

    expect(settings.estimateMethod, EstimateMethod.experimental);
    expect(settings.reserveCorrection, AppSettings.maxReserveCorrection);
  });

  test('plik sprzed wersji 0.3.2 ma 10 s przygotowania i język telefonu', () {
    final settings = settingsFromJson({'actions': 'orange', 'timer': 'blue'});

    expect(settings.preparationFor('Plank'), const Duration(seconds: 10));
    expect(settings.missingPlates, isEmpty);
    expect(settings.language, isNull);
  });

  test('błędne strefy tętna nie zabierają ze sobą reszty ustawień', () {
    for (final zones in [
      [120, 95, 133, 152, 171],
      [95, 114],
      <int>[],
    ]) {
      final settings = settingsFromJson({
        'heartRate': {'max': 190, 'zones': zones},
        'stairMachine': 'schody-z-przyszłości',
        'authorName': 'Jan',
      });
      expect(settings.heartRateZones, isNull);
      expect(settings.stairMachine, isNull);
      expect(settings.authorName, 'Jan');
    }
  });

  test('niezrozumiały schemat znika, a pozostałe zostają', () {
    final settings = settingsFromJson({
      'schemes': [
        {'name': 'Z przyszłości', 'main': '4 fale'},
        {'main': '20 min'},
        {'name': 'Schody', 'main': '4 × 4 min, 3 min'},
      ],
    });
    expect([for (final scheme in settings.schemes) scheme.name], ['Schody']);
  });

  test('przygotowanie spoza zakresu wraca do granicy', () {
    final settings = settingsFromJson({
      'preparationSeconds': {'Plank': 900, 'Maltese': -3},
    });

    expect(settings.preparationFor('Plank'), AppSettings.maxPreparation);
    expect(settings.preparationFor('Maltese'), Duration.zero);
  });

  test('uszkodzony plik zgłasza błąd', () async {
    directory.createSync(recursive: true);
    File('${directory.path}/wyglad.json').writeAsStringSync('{');
    expect(repository.load(), throwsA(isA<StorageException>()));
  });
}
