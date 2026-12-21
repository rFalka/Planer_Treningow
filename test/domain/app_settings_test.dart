import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/app_settings.dart';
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
}
