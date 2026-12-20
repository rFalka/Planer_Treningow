import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/app_settings.dart';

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
}
