import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/domain/app_settings.dart';
import 'package:planer_treningow/domain/heart_rate_zones.dart';
import 'package:planer_treningow/domain/protocol_notation.dart';
import 'package:planer_treningow/domain/protocol_template.dart';
import 'package:planer_treningow/domain/recording/workout_scheme.dart';
import 'package:planer_treningow/ui/editor/special_kind.dart';
import 'package:planer_treningow/ui/editor/special_menu.dart';
import 'package:planer_treningow/ui/protocol/template_sheet.dart';
import 'package:planer_treningow/ui/recording/scheme_sheet.dart';
import 'package:planer_treningow/ui/recording/zone_choice.dart';
import 'package:planer_treningow/ui/settings_controller.dart';
import 'package:planer_treningow/ui/theme.dart';
import 'package:planer_treningow/ui/widgets/option_card.dart';
import 'package:planer_treningow/ui/widgets/protocol_overview.dart';

import 'fakes.dart';

final _own = WorkoutScheme('Moje 4 × 4', parseProtocol('4 × 4 min, 3 min'));
final _zones = (source: ownZones, zones: HeartRateZones.fromMax(180));

/// Okno z opcjami: jak je otworzyć i jakie karty ma pokazać.
typedef _Sheet = ({
  String name,
  Future<Object?> Function(BuildContext context) open,
  List<String> titles,
});

final _sheets = <_Sheet>[
  (
    name: 'Element części głównej',
    open: chooseTemplate,
    titles: [for (final template in ProtocolTemplate.layouts) template.name],
  ),
  (
    name: 'Techniki specjalistyczne',
    open: showSpecialMenu,
    titles: [for (final kind in SpecialKind.values) kind.label],
  ),
  (
    name: 'Wybierz schemat',
    open: (context) => chooseScheme(context, plans: FakePlanRepository([])),
    titles: [_own.name, for (final scheme in WorkoutScheme.common) scheme.name],
  ),
  (
    name: 'Których stref użyć?',
    open: (context) => chooseZones(context, choices: [_zones], current: _zones),
    titles: [ownZones, 'Wpisz inne…'],
  ),
];

void main() {
  Object? chosen;

  /// Otwiera [sheet] na ekranie [size]; na wysokim widać wszystko naraz.
  Future<void> open(
    WidgetTester tester,
    _Sheet sheet, {
    AppStyle style = AppStyle.black,
    Size size = const Size(390, 4000),
  }) async {
    chosen = null;
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final settings = SettingsController(FakeSettingsRepository());
    await settings.change(const AppSettings().withScheme(_own));
    await tester.pumpWidget(
      SettingsScope(
        controller: settings,
        child: MaterialApp(
          theme: buildTheme(style),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async => chosen = await sheet.open(context),
                child: const Text('Otwórz'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Otwórz'));
    await tester.pumpAndSettle();
  }

  /// Kolor i kształt karty albo okna.
  Material surfaceOf(WidgetTester tester, Finder owner) => tester
      .widgetList<Material>(
        find.descendant(of: owner, matching: find.byType(Material)),
      )
      .first;

  /// Każdy z [titles] stoi na własnej karcie w innym kolorze niż okno.
  void expectSeparateCards(WidgetTester tester, List<String> titles) {
    final cards = find.byType(OptionCard);
    expect(cards, findsNWidgets(titles.length));
    final background = surfaceOf(tester, find.byType(BottomSheet)).color;
    for (final (index, title) in titles.indexed) {
      final card = cards.at(index);
      expect(
        find.descendant(of: card, matching: find.text(title)),
        findsOneWidget,
      );
      expect(surfaceOf(tester, card).color, isNot(background));
      if (index == 0) continue;
      final above = tester.getRect(cards.at(index - 1));
      expect(
        tester.getRect(card).top - above.bottom,
        greaterThanOrEqualTo(OptionCard.gap),
      );
    }
  }

  for (final sheet in _sheets) {
    group(sheet.name, () {
      for (final style in AppStyle.values) {
        testWidgets('ma osobne karty, motyw ${style.name}', (tester) async {
          await open(tester, sheet, style: style);
          expect(find.text(sheet.name), findsOneWidget);
          expectSeparateCards(tester, sheet.titles);
          // Ciemne okno na ciemnym ekranie musi mieć widoczny początek.
          final window = surfaceOf(tester, find.byType(BottomSheet));
          final shape = window.shape! as RoundedRectangleBorder;
          expect(shape.side.style == BorderStyle.solid, style.isDark);
        });
      }

      testWidgets('mieści się na wąskim ekranie z dużym tekstem', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await open(tester, sheet, size: const Size(320, 568));
        final last = find.text(sheet.titles.last);
        await tester.scrollUntilVisible(
          last,
          200,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.pumpAndSettle();
        await tester.tap(last);
        await tester.pumpAndSettle();
        expect(find.byType(BottomSheet), findsNothing);
        expect(chosen, isNotNull);
      });
    });
  }

  testWidgets('protokoły z badań też są na osobnych kartach', (tester) async {
    await open(tester, _sheets.first);
    await tester.tap(find.text('Z badań'));
    await tester.pumpAndSettle();
    expectSeparateCards(tester, [
      for (final template in ProtocolTemplate.studied) template.name,
    ]);
  });

  testWidgets('nad tytułem i pod wykresem karty jest mało miejsca', (
    tester,
  ) async {
    await open(tester, _sheets.first);
    final card = tester.getRect(find.byType(OptionCard).first);
    final title = tester.getRect(find.text('Równe interwały'));
    final strip = tester.getRect(find.byType(ProtocolStrip).first);
    expect(title.top - card.top, 10);
    expect(card.bottom - strip.bottom, 12);
  });

  testWidgets('ostatnia karta nie wchodzi pod pasek systemu', (tester) async {
    addTearDown(tester.view.resetPadding);
    for (final (bar, space) in [(0.0, 24), (34.0, 46)]) {
      tester.view.padding = FakeViewPadding(bottom: bar);
      await open(tester, _sheets[1]);
      final last = tester.getRect(find.byType(OptionCard).last);
      expect(4000 - last.bottom, space);
      await tester.tapAt(last.center);
      await tester.pumpAndSettle();
    }
  });

  testWidgets('własny schemat ma na karcie przycisk usuwania', (tester) async {
    await open(tester, _sheets[2]);
    await tester.tap(find.byTooltip('Usuń schemat Moje 4 × 4'));
    await tester.pumpAndSettle();
    // Usunięcie to nie wybór, więc okno zostaje otwarte.
    expect(chosen, isNull);
    expectSeparateCards(tester, [
      for (final scheme in WorkoutScheme.common) scheme.name,
    ]);
  });

  testWidgets('przy używanych strefach stoi znak wyboru', (tester) async {
    await open(tester, _sheets.last);
    Finder iconOf(String title) => find.descendant(
      of: find.widgetWithText(OptionCard, title),
      matching: find.byType(Icon),
    );
    IconData? icon(String title) => tester.widget<Icon>(iconOf(title)).icon;
    expect(icon(ownZones), Icons.check_rounded);
    expect(icon('Wpisz inne…'), Icons.chevron_right_rounded);
  });
}
