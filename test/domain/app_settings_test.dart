import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/app_settings.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/heart_rate_zones.dart';
import 'package:planer_treningow/domain/intensity.dart';
import 'package:planer_treningow/domain/intensity_targets.dart';
import 'package:planer_treningow/domain/language.dart';
import 'package:planer_treningow/domain/protocol_notation.dart';
import 'package:planer_treningow/domain/recording/workout_scheme.dart';
import 'package:planer_treningow/domain/strength_model.dart';

void main() {
  test('na początku motyw zależy od systemu', () {
    const settings = AppSettings();
    expect(settings.followsSystem, isTrue);
    expect(settings.styleFor(systemIsDark: false), AppStyle.light);
    expect(settings.styleFor(systemIsDark: true), AppStyle.black);
  });

  test('wybrany motyw nie zależy od systemu i daje się wyłączyć', () {
    final sand = const AppSettings().withStyle(AppStyle.sand);
    expect(sand.styleFor(systemIsDark: true), AppStyle.sand);
    expect(sand.withStyle(null), const AppSettings());
  });

  test(
    'ekran domyślnie nie gaśnie, a przywrócenie wyglądu tego nie zmienia',
    () {
      expect(const AppSettings().keepScreenOn, isTrue);
      final settings = const AppSettings()
          .withKeepScreenOn(false)
          .withStyle(AppStyle.sand);
      expect(settings.hasDefaultAppearance, isFalse);
      expect(
        settings.withDefaultAppearance(),
        const AppSettings(keepScreenOn: false),
      );
      expect(settings.withDefaultAppearance().hasDefaultAppearance, isTrue);
    },
  );

  test('moc progowa ma granice i daje się usunąć', () {
    final settings = const AppSettings().withThresholdPower(220);
    expect(settings.thresholdPower, 220);
    expect(settings, isNot(const AppSettings()));
    expect(settings.withDefaultAppearance().thresholdPower, 220);
    expect(settings.withThresholdPower(null), const AppSettings());
    for (final power in [0, 49, 701]) {
      expect(
        () => settings.withThresholdPower(power),
        throwsA(isA<ValidationException>()),
      );
    }
  });

  test('intensywność z planu zamienia się na tętno i waty', () {
    final targets = AppSettings(
      heartRateZones: HeartRateZones.fromMax(200),
      thresholdPower: 250,
    ).intensityTargets;
    expect(targets.describe(ZoneIntensity(2)), '120–140 ud./min');
    expect(targets.describe(HeartRateIntensity(85)), '170 ud./min');
    expect(targets.describe(ThresholdIntensity(90)), '225 W');
    for (final intensity in [
      const AllOutIntensity(),
      const TargetIntensity(),
      PerceivedIntensity(7),
      null,
    ]) {
      expect(targets.describe(intensity), isNull);
    }
    const unknown = IntensityTargets();
    expect(unknown.describe(ZoneIntensity(2)), isNull);
    expect(unknown.describe(ThresholdIntensity(90)), isNull);
  });

  test('podpis bez odstępów na brzegach przetrwa przywrócenie wyglądu', () {
    final settings = const AppSettings()
        .withAuthorName('  Jan Kubasiak ')
        .withStyle(AppStyle.sand);
    expect(settings.authorName, 'Jan Kubasiak');
    expect(settings.withDefaultAppearance().authorName, 'Jan Kubasiak');
  });

  test('zmiana jednego wyboru nie rusza pozostałych', () {
    final settings = const AppSettings()
        .withStyle(AppStyle.graphite)
        .withActions(AccentColor.green)
        .withTimer(AccentColor.pink);
    expect(
      settings,
      const AppSettings(
        style: AppStyle.graphite,
        actions: AccentColor.green,
        timer: AccentColor.pink,
      ),
    );
    expect(settings, isNot(const AppSettings()));
  });

  group('szacunek 1RM', () {
    test('domyślnie model klasyczny i poprawka RIR +1', () {
      const settings = AppSettings();

      expect(settings.estimateMethod, EstimateMethod.classic);
      expect(settings.reserveCorrection, 1.0);
      expect(settings.oneRepMaxModel, isA<ClassicModel>());
    });

    test('model eksperymentalny bierze poprawkę z ustawień', () {
      final settings = const AppSettings()
          .withEstimateMethod(EstimateMethod.experimental)
          .withReserveCorrection(2);

      final model = settings.oneRepMaxModel;

      expect(model, isA<ExperimentalModel>());
      expect((model as ExperimentalModel).reserveCorrection, 2);
    });

    test('poprawka idzie co 0,5 w granicach 0–3', () {
      const settings = AppSettings();

      expect(settings.withReserveCorrection(1.3).reserveCorrection, 1.5);
      expect(settings.withReserveCorrection(-1).reserveCorrection, 0);
      expect(settings.withReserveCorrection(9).reserveCorrection, 3);
    });

    test('przywrócenie wyglądu nie zmienia modelu ani poprawki', () {
      final settings = const AppSettings(style: AppStyle.sand)
          .withEstimateMethod(EstimateMethod.experimental)
          .withReserveCorrection(0.5);

      final restored = settings.withDefaultAppearance();

      expect(restored.estimateMethod, EstimateMethod.experimental);
      expect(restored.reserveCorrection, 0.5);
      expect(restored.hasDefaultAppearance, isTrue);
    });
  });

  group('asystent', () {
    test('korekta w trakcie i sygnały domyślnie włączone', () {
      const settings = AppSettings();

      expect(settings.correctsSets, isTrue);
      expect(settings.showsSignals, isTrue);
      expect(settings.withCorrectsSets(false).correctsSets, isFalse);
      expect(settings.withShowsSignals(false).showsSignals, isFalse);
    });

    test('lżejszy tydzień trwa 7 dni od włączenia', () {
      final from = DateTime(2026, 12, 21, 10);
      final settings = const AppSettings().withLighterWeekFrom(from);

      expect(settings.lighterWeekUntil, DateTime(2026, 12, 28, 10));
      expect(settings.isLighterWeek(from), isTrue);
      expect(settings.isLighterWeek(DateTime(2026, 12, 28, 9)), isTrue);
      expect(settings.isLighterWeek(DateTime(2026, 12, 28, 10)), isFalse);
      expect(settings.isLighterWeek(DateTime(2026, 12, 20)), isFalse);
      expect(settings.withLighterWeekFrom(null).isLighterWeek(from), isFalse);
    });

    test('przywrócenie wyglądu nie kończy lżejszego tygodnia', () {
      final settings = const AppSettings(style: AppStyle.sand)
          .withShowsSignals(false)
          .withLighterWeekFrom(DateTime(2026, 12, 21));

      final restored = settings.withDefaultAppearance();

      expect(restored.showsSignals, isFalse);
      expect(restored.lighterWeekFrom, DateTime(2026, 12, 21));
    });
  });

  test('przygotowanie pamięta się osobno dla każdego ćwiczenia', () {
    final settings = const AppSettings()
        .withPreparationFor('Plank', const Duration(seconds: 5))
        .withPreparationFor('Iron Cross', const Duration(seconds: 90));

    expect(settings.preparationFor('Plank'), const Duration(seconds: 5));
    expect(settings.preparationFor('Iron Cross'), AppSettings.maxPreparation);
    expect(settings.preparationFor('Maltese'), AppSettings.defaultPreparation);
    expect(settings, isNot(const AppSettings()));

    final restored = settings
        .withPreparationFor('Plank', AppSettings.defaultPreparation)
        .withPreparationFor('Iron Cross', AppSettings.defaultPreparation);
    expect(restored, const AppSettings());
    expect(restored.hashCode, const AppSettings().hashCode);
  });

  test('język: wybrany albo z telefonu', () {
    const settings = AppSettings();
    expect(settings.languageFor('pl'), Language.polish);
    expect(settings.languageFor('en'), Language.english);
    expect(settings.languageFor('de'), Language.english);

    final chosen = settings.withLanguage(Language.polish);
    expect(chosen.languageFor('en'), Language.polish);
    expect(chosen.withLanguage(null), settings);
  });

  test('schemat o tej samej nazwie zastępuje poprzedni', () {
    final long = WorkoutScheme('Schody', parseProtocol('4 × 4 min, 3 min'));
    final short = WorkoutScheme('Schody', parseProtocol('3 × 4 min, 3 min'));
    final run = WorkoutScheme('Bieg', parseProtocol('20 min'));
    final settings = const AppSettings().withScheme(long).withScheme(run);
    expect(settings.schemes, [run, long]);
    expect(settings, isNot(const AppSettings()));
    expect(settings.withDefaultAppearance().schemes, settings.schemes);

    final changed = settings.withScheme(short);
    expect(changed.schemes, [short, run]);
    expect(changed, isNot(settings));
    expect(
      changed.withoutScheme(short).withoutScheme(run),
      const AppSettings(),
    );
  });
}
