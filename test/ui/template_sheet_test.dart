import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/domain/app_settings.dart';
import 'package:planer_treningow/domain/protocol_template.dart';
import 'package:planer_treningow/ui/protocol/template_sheet.dart';
import 'package:planer_treningow/ui/theme.dart';
import 'package:planer_treningow/ui/widgets/option_card.dart';

void main() {
  ProtocolTemplate? chosen;

  /// Otwiera okno na ekranie [size]; na wysokim widać wszystkie opcje naraz.
  Future<void> open(
    WidgetTester tester, {
    AppStyle style = AppStyle.black,
    Size size = const Size(390, 4000),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(style),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async => chosen = await chooseTemplate(context),
              child: const Text('Otwórz'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Otwórz'));
    await tester.pumpAndSettle();
  }

  for (final style in AppStyle.values) {
    testWidgets('opcje są na osobnych kartach, motyw ${style.name}', (
      tester,
    ) async {
      await open(tester, style: style);
      Color colorOf(Finder owner) => tester
          .widgetList<Material>(
            find.descendant(of: owner, matching: find.byType(Material)),
          )
          .first
          .color!;

      void check(List<ProtocolTemplate> templates) {
        final cards = find.byType(OptionCard);
        expect(cards, findsNWidgets(templates.length));
        final background = colorOf(find.byType(BottomSheet));
        for (final (index, template) in templates.indexed) {
          final card = cards.at(index);
          expect(
            find.descendant(of: card, matching: find.text(template.name)),
            findsOneWidget,
          );
          expect(colorOf(card), isNot(background));
          if (index > 0) {
            final above = tester.getRect(cards.at(index - 1));
            expect(tester.getRect(card).top - above.bottom, OptionCard.gap);
          }
        }
      }

      check(ProtocolTemplate.layouts);
      await tester.tap(find.text('Z badań'));
      await tester.pumpAndSettle();
      check(ProtocolTemplate.studied);
    });
  }

  testWidgets('mieszczą się na wąskim ekranie z dużym tekstem', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, size: const Size(320, 568));
    await tester.tap(find.text('Z badań'));
    await tester.pumpAndSettle();
    final last = ProtocolTemplate.studied.last;
    await tester.scrollUntilVisible(
      find.text(last.name),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(last.name));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(chosen?.name, last.name);
  });
}
