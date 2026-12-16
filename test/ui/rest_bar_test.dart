import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/ui/widgets/rest_bar.dart';

void main() {
  Future<void> show(WidgetTester tester, {Duration sideRest = Duration.zero}) =>
      tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            bottomNavigationBar: RestBar(
              rest: const Duration(minutes: 2),
              sideRest: sideRest,
            ),
          ),
        ),
      );

  testWidgets('osobne odliczanie przy zmianie strony i po serii', (
    tester,
  ) async {
    await show(tester, sideRest: const Duration(minutes: 1));
    await tester.tap(find.text('Zmiana strony 1 min'));
    await tester.pump(const Duration(seconds: 10));
    expect(find.text('0:50'), findsOneWidget);

    await tester.pump(const Duration(seconds: 50));
    expect(find.text('Koniec przerwy. Następna:'), findsOneWidget);

    await tester.tap(find.text('Po serii 2 min'));
    await tester.pump(const Duration(seconds: 10));
    expect(find.text('1:50'), findsOneWidget);
    await tester.tap(find.text('Pomiń'));
    await tester.pump();
    expect(find.text('Przerwa:'), findsOneWidget);
  });

  testWidgets('zwykłe ćwiczenie ma jeden przycisk', (tester) async {
    await show(tester);
    expect(find.text('Przerwa: 2 min'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);
    expect(find.textContaining('Zmiana strony'), findsNothing);
  });
}
