import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/domain/app_settings.dart';
import 'package:planer_treningow/ui/app.dart';
import 'package:planer_treningow/ui/settings_controller.dart';
import 'package:planer_treningow/ui/palette.dart';

import 'fakes.dart';

void main() {
  late FakeSettingsRepository saved;

  setUp(() => saved = FakeSettingsRepository());

  Future<void> open(
    WidgetTester tester, {
    Size screen = const Size(412, 892),
  }) async {
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      PlannerApp(
        plans: FakePlanRepository(),
        samples: FakePlanRepository([shortPlan]),
        history: FakeHistoryRepository(),
        settings: await SettingsController.load(saved),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ustawienia'));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      80,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  ColorScheme shown(WidgetTester tester) =>
      Theme.of(tester.element(find.text('Motyw'))).colorScheme;

  testWidgets('motyw działa od razu i zostaje zapamiętany', (tester) async {
    await open(tester);
    expect(shown(tester).surface, buildColors(AppStyle.light).surface);

    await tap(tester, find.text('Grafitowy'));
    expect(shown(tester).surface, buildColors(AppStyle.graphite).surface);
    expect(saved.value, const AppSettings(style: AppStyle.graphite));
  });

  testWidgets('kolory wybiera się osobno', (tester) async {
    await open(tester);
    await tap(tester, find.byTooltip('Kolor główny: Zielony'));
    await tap(tester, find.byTooltip('Kolor odliczania: Różowy'));
    expect(
      saved.value,
      const AppSettings(actions: AccentColor.green, timer: AccentColor.pink),
    );

    await tap(tester, find.text('Przywróć domyślny wygląd'));
    expect(saved.value, const AppSettings());
    expect(find.text('Przywróć domyślny wygląd'), findsNothing);
  });

  testWidgets('dopasowanie do systemu można wyłączyć i włączyć', (
    tester,
  ) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await open(tester);
    expect(shown(tester).surface, Colors.black);

    await tap(tester, find.text('Dopasuj do systemu'));
    expect(saved.value.style, AppStyle.black);
    await tap(tester, find.text('Piaskowy'));
    expect(shown(tester).brightness, Brightness.light);
    await tap(tester, find.text('Dopasuj do systemu'));
    expect(saved.value.followsSystem, isTrue);
    expect(shown(tester).surface, Colors.black);
  });

  testWidgets('ekran może gasnąć, a wygląd zostaje', (tester) async {
    await open(tester);
    await tap(tester, find.text('Ekran nie gaśnie'));
    await tap(tester, find.byTooltip('Kolor główny: Zielony'));
    expect(
      saved.value,
      const AppSettings(actions: AccentColor.green, keepScreenOn: false),
    );

    // Przywrócenie wyglądu nie zmienia ustawienia ekranu.
    await tap(tester, find.text('Przywróć domyślny wygląd'));
    expect(saved.value, const AppSettings(keepScreenOn: false));
  });

  testWidgets('nieudany zapis pokazuje komunikat', (tester) async {
    saved.failuresLeft = 1;
    await open(tester);
    await tap(tester, find.text('Czarny'));
    expect(shown(tester).surface, Colors.black);
    expect(find.text('Brak miejsca na dysku.'), findsOneWidget);
  });

  testWidgets('mieści się na małym ekranie z dużym tekstem', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await open(tester, screen: const Size(320, 568));
    await tap(tester, find.byTooltip('Kolor odliczania: Czarno-biały'));
    expect(saved.value.timer, AccentColor.mono);
  });

  test('uszkodzony plik nie blokuje startu', () async {
    saved.isBroken = true;
    final controller = await SettingsController.load(saved);
    expect(controller.current, const AppSettings());
  });
}
