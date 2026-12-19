import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/set_result.dart';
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
  late FakeHistoryRepository history;

  setUp(() => history = FakeHistoryRepository());

  Future<void> openCalculator(WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      PlannerApp(
        plans: FakePlanRepository(),
        samples: FakePlanRepository([shortPlan]),
        history: history,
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

  testWidgets('z masą ciała liczy 1RM z masy i podaje obciążenia', (
    tester,
  ) async {
    final day = DateTime(2026, 12, 12, 18);
    history.saved.add(
      CompletedWorkout(
        workoutName: 'Dipy',
        startedAt: day,
        finishedAt: day.add(const Duration(hours: 1)),
        bodyWeightKg: 79,
        logs: [
          ExerciseLog(
            exerciseName: 'Dip',
            results: [SetResult(measure: Measure.reps, value: 8)],
          ),
        ],
      ),
    );
    await openCalculator(tester);
    await tester.tap(find.text('Z masą ciała'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(_field('Masa ciała (kg)')).controller!.text,
      '79',
    );

    await tester.enterText(_field('Masa ciała (kg)'), '80');
    await tester.enterText(_field('Obciążenie (kg)'), '20');
    await tester.enterText(_field('Powtórzenia'), '5');
    await tester.pumpAndSettle();
    // (80 + 20) × (1 + 5 / 30) ≈ 116,7 kg, czyli obciążenie ok. 36,5 kg.
    expect(find.text('116,5 kg'), findsOneWidget);
    expect(find.text('Masa ciała 80 kg, obciążenie +36,5 kg'), findsOneWidget);
    expect(find.text('+20 kg'), findsOneWidget);

    // Bez obciążenia liczy się sama masa ciała.
    await tester.enterText(_field('Obciążenie (kg)'), '');
    await tester.pumpAndSettle();
    expect(find.text('Szacowany 1RM'), findsOneWidget);
  });
}
