import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/ui/widgets/install_hint.dart';

void main() {
  test('poza przeglądarką wskazówki nie ma', () {
    expect(showsInstallHint, isFalse);
  });

  testWidgets('wskazówka mówi, jak dodać Planer, i daje się schować', (
    tester,
  ) async {
    var hidden = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: InstallHint(onHide: () => hidden = true)),
      ),
    );
    expect(find.text('Dodaj Planer do ekranu początkowego'), findsOneWidget);
    expect(find.textContaining('Do ekranu początkowego'), findsOneWidget);
    await tester.tap(find.text('Ukryj'));
    expect(hidden, isTrue);
  });
}
