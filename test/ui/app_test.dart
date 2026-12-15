import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/data/plan_repository.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/domain/workout_session.dart';
import 'package:planer_treningow/ui/app.dart';
import 'package:planer_treningow/ui/session_screen.dart';
import 'package:planer_treningow/ui/widgets/number_field.dart';

import 'fakes.dart';

Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (widget) => widget is NumberField && widget.label == label,
  ),
  matching: find.byType(TextField),
);

/// Ustawia rozmiar ekranu; domyślny w testach to poziome 800 × 600.
void _useScreen(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

const _typicalPhone = Size(412, 892);

/// Szerokość najmniejszego iPhone'a.
const _smallPhone = Size(320, 568);

void main() {
  late FakeHistoryRepository history;

  setUp(() => history = FakeHistoryRepository());

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  /// Przechodzi od listy treningów do pierwszego ćwiczenia.
  Future<void> startWorkout(
    WidgetTester tester, {
    Size screen = _typicalPhone,
  }) async {
    _useScreen(tester, screen);
    await tester.pumpWidget(
      PlannerApp(plans: FakePlanRepository([shortPlan]), history: history),
    );
    await tester.pumpAndSettle();
    await tapText(tester, 'Krótki trening');
    await tapText(tester, 'Rozpocznij trening');
  }

  Future<void> swipeToNext(WidgetTester tester) async {
    await tester.fling(find.byType(PageView), const Offset(-400, 0), 1000);
    await tester.pumpAndSettle();
  }

  testWidgets('cały trening: od wyboru do historii', (tester) async {
    await startWorkout(tester);
    expect(find.text('Arm Circles'), findsOneWidget);
    expect(find.text('Zapisz serię'), findsNothing);

    await swipeToNext(tester);
    expect(find.text('Squat'), findsOneWidget);
    expect(find.text('2-1'), findsOneWidget);
    expect(find.text('30x1'), findsOneWidget);

    await tester.enterText(_field('Powtórzenia'), '8');
    await tester.enterText(_field('Ciężar (kg)'), '62,5');
    await tester.enterText(_field('RIR'), '2');
    await tapText(tester, 'Zapisz serię');
    expect(find.text('8 powt. × 62,5 kg · RIR 2'), findsOneWidget);

    // Druga seria podpowiada ciężar z pierwszej.
    await tapText(tester, 'Zapisz serię');
    expect(find.text('6 powt. × 62,5 kg'), findsOneWidget);
    expect(find.text('Zapisz serię'), findsNothing);

    await tapText(tester, 'Następne');
    await tapText(tester, 'Zapisz serię');
    await tapText(tester, 'Zakończ trening');

    expect(find.text('Podsumowanie'), findsOneWidget);
    expect(history.saved.single.totalSets, 3);

    await tapText(tester, 'Wróć do treningów');
    await tapText(tester, 'Historia');
    await tapText(tester, 'Krótki trening');
    expect(find.text('Seria 1: 3 długości'), findsOneWidget);
  });

  testWidgets('ćwiczenie na czas odlicza po kliknięciu', (tester) async {
    await startWorkout(tester);
    await tester.tap(find.text('Odliczaj'));
    await tester.pump(const Duration(seconds: 10));
    expect(find.text('0:20'), findsOneWidget);

    await tester.tap(find.text('Pauza'));
    await tester.pump(const Duration(minutes: 1));
    expect(find.text('0:20'), findsOneWidget);

    await tester.tap(find.text('Wznów'));
    await tester.pump(const Duration(seconds: 20));
    expect(find.text('Gotowe'), findsOneWidget);
  });

  testWidgets('przerwa trwa po przejściu do innego ćwiczenia', (tester) async {
    await startWorkout(tester);
    await swipeToNext(tester);
    await tester.tap(find.text('Start'));
    await tester.pump(const Duration(seconds: 60));
    expect(find.text('2:00'), findsOneWidget);

    await tester.fling(find.byType(PageView), const Offset(-400, 0), 1000);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 59));
    expect(find.text('Farmers Carry'), findsOneWidget);
    expect(find.text('1:00'), findsOneWidget);

    await tester.pump(const Duration(seconds: 60));
    expect(find.text('Koniec przerwy. Następna: 1 min 30 s'), findsOneWidget);
  });

  testWidgets('błędne dane pokazują komunikat i nic nie zapisują', (
    tester,
  ) async {
    await startWorkout(tester);
    await swipeToNext(tester);

    await tester.enterText(_field('Powtórzenia'), '');
    await tapText(tester, 'Zapisz serię');
    expect(find.text('Powtórzenia: wpisz liczbę.'), findsOneWidget);

    await tester.enterText(_field('Powtórzenia'), '8');
    await tester.enterText(_field('Ciężar (kg)'), '5000');
    await tapText(tester, 'Zapisz serię');
    expect(find.text('Ciężar: podaj od 0 do 1000 kg.'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsNothing);
  });

  testWidgets('przyciski + i − zmieniają wartość', (tester) async {
    await startWorkout(tester);
    await swipeToNext(tester);
    await tester.tap(find.byTooltip('Powtórzenia: więcej'));
    await tester.tap(find.byTooltip('Ciężar (kg): więcej'));
    await tester.tap(find.byTooltip('Ciężar (kg): więcej'));
    await tester.tap(find.byTooltip('RIR: więcej'));
    await tapText(tester, 'Zapisz serię');
    expect(find.text('7 powt. × 22,5 kg · RIR 2'), findsOneWidget);
  });

  testWidgets('serię można cofnąć', (tester) async {
    await startWorkout(tester);
    await swipeToNext(tester);
    await tapText(tester, 'Zapisz serię');
    await tester.tap(find.byTooltip('Cofnij serię'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_circle), findsNothing);
  });

  testWidgets('ikona otwiera uwagi i objaśnienie tempa', (tester) async {
    await startWorkout(tester);
    expect(find.byTooltip('Opis ćwiczenia'), findsNothing);

    await swipeToNext(tester);
    await tester.tap(find.byTooltip('Opis ćwiczenia'));
    await tester.pumpAndSettle();
    expect(find.text('Whole foot on the floor'), findsOneWidget);
    expect(find.textContaining('Faza ekscentryczna: 3 s'), findsOneWidget);
  });

  testWidgets('porzucenie treningu z wynikami wymaga potwierdzenia', (
    tester,
  ) async {
    await startWorkout(tester);
    await swipeToNext(tester);
    await tapText(tester, 'Zapisz serię');

    await tester.tap(find.byTooltip('Porzuć trening'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Wróć do treningu');
    expect(find.text('Squat'), findsOneWidget);

    await tester.tap(find.byTooltip('Porzuć trening'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Porzuć');
    expect(find.text('Plan testowy'), findsOneWidget);
    expect(history.saved, isEmpty);
  });

  testWidgets('nieudany zapis można ponowić bez utraty wyników', (
    tester,
  ) async {
    history.failuresLeft = 1;
    await startWorkout(tester);
    await swipeToNext(tester);
    await tapText(tester, 'Zapisz serię');
    await tapText(tester, 'Zakończ');
    await tester.tap(find.widgetWithText(FilledButton, 'Zakończ'));
    await tester.pumpAndSettle();
    expect(find.text('Brak miejsca na dysku.'), findsOneWidget);

    await tapText(tester, 'Spróbuj ponownie');
    expect(find.text('Wróć do treningów'), findsOneWidget);
    expect(history.saved, hasLength(1));
  });

  testWidgets('pusta historia ma objaśnienie', (tester) async {
    await tester.pumpWidget(
      PlannerApp(plans: FakePlanRepository([shortPlan]), history: history),
    );
    await tester.pumpAndSettle();
    await tapText(tester, 'Historia');
    expect(find.text('Tu pojawią się ukończone treningi.'), findsOneWidget);
  });

  testWidgets('na wąskim ekranie w polu mieści się ciężar z ułamkiem', (
    tester,
  ) async {
    await startWorkout(tester, screen: _smallPhone);
    await swipeToNext(tester);

    // Pole samo przewija zbyt długi tekst, więc nie zgłosi przepełnienia.
    expect(
      tester.getSize(_field('Ciężar (kg)')).width,
      greaterThanOrEqualTo(88),
    );
  });

  testWidgets('wbudowane plany mieszczą się na małym ekranie', (tester) async {
    // Czcionka testowa jest dużo szersza od prawdziwej, więc test obejmuje
    // też powiększony tekst.
    _useScreen(tester, _smallPhone);

    final plans = await tester.runAsync(
      AssetPlanRepository(rootBundle).loadAll,
    );
    for (final workout in plans!.expand((TrainingPlan plan) => plan.workouts)) {
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: SessionScreen(
            session: WorkoutSession(
              workout: workout,
              startedAt: DateTime(2026),
            ),
            history: history,
          ),
        ),
      );
      // Przepełnienie układu zgłasza wyjątek, który kończy test błędem.
      for (var step = 1; step < workout.steps.length; step++) {
        await tapText(tester, 'Następne');
      }
      expect(find.text('Zakończ trening'), findsOneWidget);
    }
  });
}
