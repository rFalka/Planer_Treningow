import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/ui/app.dart';
import 'package:planer_treningow/ui/settings_controller.dart';
import 'package:planer_treningow/ui/widgets/number_field.dart';

import 'fakes.dart';

Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (widget) => widget is NumberField && widget.label == label,
  ),
  matching: find.byType(TextField),
);

void main() {
  Future<void> openCalculator(WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      PlannerApp(
        plans: FakePlanRepository(),
        samples: FakePlanRepository([shortPlan]),
        history: FakeHistoryRepository(),
        settings: SettingsController(FakeSettingsRepository()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Narzędzia'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kalkulator 1RM'));
    await tester.pumpAndSettle();
  }

  testWidgets('kalkulator 1RM liczy z ciężaru, powtórzeń i RIR', (
    tester,
  ) async {
    await openCalculator(tester);
    expect(find.textContaining('Wpisz ciężar'), findsOneWidget);

    await tester.enterText(_field('Ciężar (kg)'), '100');
    await tester.enterText(_field('Powtórzenia'), '5');
    await tester.pumpAndSettle();
    // 100 × (1 + 5 / 30) ≈ 116,7, zaokrąglone do 0,5 kg.
    expect(find.text('116,5 kg'), findsNWidgets(2));
    expect(find.text('100 kg'), findsOneWidget);

    await tester.tap(find.byTooltip('RIR 2'));
    await tester.pumpAndSettle();
    // RIR dolicza się do powtórzeń: jak 7 powt. do upadku.
    expect(find.text('123,5 kg'), findsNWidgets(2));
  });

  testWidgets('bez powtórzeń nie ma wyniku', (tester) async {
    await openCalculator(tester);
    await tester.enterText(_field('Ciężar (kg)'), '100');
    await tester.enterText(_field('Powtórzenia'), '0');
    await tester.pumpAndSettle();
    expect(find.text('Szacowany 1RM'), findsNothing);
  });
}
