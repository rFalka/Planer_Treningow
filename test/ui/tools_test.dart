import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/set_result.dart';
import 'package:planer_treningow/ui/app.dart';
import 'package:planer_treningow/ui/settings_controller.dart';
import 'package:planer_treningow/ui/widgets/choice_pill.dart';
import 'package:planer_treningow/ui/widgets/number_field.dart';
import 'package:planer_treningow/ui/widgets/segmented_pills.dart';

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

  Future<void> openCalculator(
    WidgetTester tester, {
    String name = 'Kalkulator 1RM',
    SettingsController? settings,
  }) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      PlannerApp(
        plans: FakePlanRepository(),
        samples: FakePlanRepository([shortPlan]),
        history: history,
        clients: FakeClientRepository(),
        settings: settings ?? SettingsController(FakeSettingsRepository()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Narzędzia'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(name));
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

  group('tabela % 1RM', () {
    const field = 'Twój 1RM (kg)';

    /// Pole siatki z nazwą dla czytnika ekranu.
    Finder cell(String label) => find.bySemanticsLabel(label);

    testWidgets('od procentu podaje ciężar, wzór i zakres z badań', (
      tester,
    ) async {
      await openCalculator(tester, name: 'Tabela % 1RM');
      expect(find.text('80%'), findsOneWidget);
      expect(find.text('7–13'), findsOneWidget);
      // Bez 1RM zostają same procenty.
      expect(find.text('–'), findsNWidgets(11));

      await tester.enterText(_field(field), '150');
      await tester.pumpAndSettle();
      expect(find.text('–'), findsNothing);
      expect(find.text('120'), findsOneWidget);
      expect(find.text('142,5'), findsOneWidget);
      await tester.tap(find.byTooltip('$field: więcej'));
      await tester.pumpAndSettle();
      expect(find.text('152,5'), findsNWidgets(2));
      await tester.enterText(_field(field), '0');
      await tester.pumpAndSettle();
      expect(find.text('–'), findsNWidgets(11));
    });

    testWidgets('od powtórzeń z zapasem podaje procent, w RIR albo RPE', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await openCalculator(tester, name: 'Tabela % 1RM');
      SegmentedPills views() => tester.widget(find.byType(SegmentedPills));
      expect(views().selected, 0);
      await tester.tap(find.text('Od powtórzeń'));
      await tester.pumpAndSettle();
      expect(views().selected, 1);
      expect(cell('1 powt., RIR 0, 100%'), findsOneWidget);
      expect(cell('5 powt., RIR 2, 81%'), findsOneWidget);
      await tester.enterText(_field(field), '120');
      await tester.pumpAndSettle();
      expect(cell('5 powt., RIR 2, 81%, 97,5 kg'), findsOneWidget);

      List<String> chosen() => [
        for (final pill in tester.widgetList<ChoicePill>(
          find.byType(ChoicePill),
        ))
          if (pill.isSelected) pill.label,
      ];
      expect(chosen(), ['RIR']);
      await tester.tap(find.text('RPE'));
      await tester.pumpAndSettle();
      expect(chosen(), ['RPE']);
      expect(cell('5 powt., RPE 8, 81%, 97,5 kg'), findsOneWidget);
      expect(find.text('RIR 0'), findsNothing);
      semantics.dispose();
    });

    testWidgets('z kalkulatora 1RM przechodzi z gotowym wynikiem', (
      tester,
    ) async {
      await openCalculator(tester);
      await tester.enterText(_field('Ciężar (kg)'), '100');
      await tester.enterText(_field('Powtórzenia'), '5');
      await tester.pumpAndSettle();
      final button = find.text('Tabela % tego 1RM');
      await tester.scrollUntilVisible(
        button,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(_field(field)).controller!.text, '116,5');
    });

    testWidgets('mieści się na wąskim telefonie', (tester) async {
      await openCalculator(tester, name: 'Tabela % 1RM');
      tester.view.physicalSize = const Size(320, 568);
      await tester.enterText(_field(field), '222,5');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Od powtórzeń'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('RIR i RPE', () {
    final text = find.byType(TextField);

    /// Schowek, w którym zostaje to, co skopiowano; [isDenied] udaje
    /// przeglądarkę, która nie dała do niego dostępu.
    List<Object?> clipboardOf(WidgetTester tester, {bool isDenied = false}) {
      final copied = <Object?>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          if (isDenied) throw PlatformException(code: 'denied');
          copied.add(call.arguments);
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      return copied;
    }

    testWidgets('przelicza zapis z planu i pozwala go skopiować', (
      tester,
    ) async {
      final copied = clipboardOf(tester);
      await openCalculator(tester, name: 'RIR i RPE');
      await tester.enterText(text, '7-8-9');
      await tester.pumpAndSettle();
      expect(find.text('3-2-1'), findsOneWidget);
      await tester.tap(find.byTooltip('Kopiuj wynik'));
      await tester.pumpAndSettle();
      expect(copied.single, {'text': '3-2-1'});
      expect(find.text('Skopiowano: 3-2-1'), findsOneWidget);
    });

    testWidgets('bez dostępu do schowka mówi, co zrobić', (tester) async {
      clipboardOf(tester, isDenied: true);
      await openCalculator(tester, name: 'RIR i RPE');
      await tester.enterText(text, '8');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Kopiuj wynik'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Nie udało się skopiować'), findsOneWidget);
    });

    testWidgets('zmiana kierunku odwraca wynik', (tester) async {
      await openCalculator(tester, name: 'RIR i RPE');
      expect(find.text('np. 7-8-9'), findsOneWidget);
      await tester.enterText(text, '7-8,5');
      await tester.pumpAndSettle();
      expect(find.textContaining('których jest się pewnym'), findsOneWidget);
      await tester.tap(find.text('RIR → RPE'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(text).controller!.text, '3-1');
      expect(find.text('7-9'), findsOneWidget);
      expect(find.text('np. 3-2-1'), findsOneWidget);
      expect(find.textContaining('których jest się pewnym'), findsNothing);
    });

    testWidgets('mówi, czego nie rozumie, i pokazuje całą skalę', (
      tester,
    ) async {
      await openCalculator(tester, name: 'RIR i RPE');
      expect(find.text('5–6'), findsOneWidget);
      expect(
        find.text('Maksimum: ani powtórzenia, ani kilograma więcej'),
        findsOneWidget,
      );
      await tester.enterText(text, '3');
      await tester.pumpAndSettle();
      expect(find.textContaining('RPE podaj od 5 do 10'), findsOneWidget);
      expect(find.byTooltip('Kopiuj wynik'), findsNothing);
    });
  });

  group('kalkulator talerzy', () {
    const weight = 'Ciężar ze sztangą (kg)';

    testWidgets('na początku ma sztangę 20 kg', (tester) async {
      await openCalculator(tester, name: 'Kalkulator talerzy');
      expect(find.text('20 kg na stronę'), findsOneWidget);
      expect(find.text('Razem 60 kg ze sztangą 20 kg'), findsOneWidget);
    });

    testWidgets('liczy talerze dla wybranej sztangi', (tester) async {
      await openCalculator(tester, name: 'Kalkulator talerzy');
      await tester.enterText(_field(weight), '142,5');
      await tester.pumpAndSettle();
      expect(find.text('2 × 25 + 10 + 1,25 kg na stronę'), findsOneWidget);

      await tester.tap(find.text('25 kg'));
      await tester.pumpAndSettle();
      expect(find.text('2 × 25 + 5 + 2,5 + 1,25 kg na stronę'), findsOneWidget);
      expect(find.text('Razem 142,5 kg ze sztangą 25 kg'), findsOneWidget);
    });

    testWidgets('niemożliwy ciężar zamienia na najbliższy', (tester) async {
      await openCalculator(tester, name: 'Kalkulator talerzy');
      await tester.enterText(_field(weight), '101');
      await tester.pumpAndSettle();
      expect(
        find.text('Z tych talerzy nie da się złożyć 101 kg. Najbliżej:'),
        findsOneWidget,
      );
      expect(find.text('100 kg'), findsOneWidget);

      await tester.tap(find.text('102,5 kg'));
      await tester.pumpAndSettle();
      expect(find.text('Razem 102,5 kg ze sztangą 20 kg'), findsOneWidget);
    });

    testWidgets('pamięta, których talerzy nie ma na siłowni', (tester) async {
      final repository = FakeSettingsRepository();
      await openCalculator(
        tester,
        name: 'Kalkulator talerzy',
        settings: SettingsController(repository),
      );
      await tester.tap(find.byTooltip('Talerz 20 kg'));
      await tester.pumpAndSettle();
      expect(repository.value.missingPlates, {20});
      expect(find.text('15 + 5 kg na stronę'), findsOneWidget);

      await tester.tap(find.byTooltip('Talerz 20 kg'));
      await tester.pumpAndSettle();
      expect(repository.value.missingPlates, isEmpty);
    });

    testWidgets('puste pole i za duży ciężar mają podpowiedź', (tester) async {
      await openCalculator(tester, name: 'Kalkulator talerzy');
      await tester.enterText(_field(weight), '');
      await tester.pumpAndSettle();
      expect(find.textContaining('Wpisz ciężar, który'), findsOneWidget);
      await tester.enterText(_field(weight), '5000');
      await tester.pumpAndSettle();
      expect(find.text('Wpisz ciężar do 1000 kg.'), findsOneWidget);
      await tester.enterText(_field(weight), '15');
      await tester.pumpAndSettle();
      expect(find.text('Sama sztanga waży 20 kg.'), findsOneWidget);
    });
  });
}
