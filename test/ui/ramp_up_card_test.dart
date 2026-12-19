import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/domain/ramp_up.dart';
import 'package:planer_treningow/ui/widgets/ramp_up_card.dart';

void main() {
  testWidgets('ciężar docelowy podany z zewnątrz trafia do pola', (
    tester,
  ) async {
    final rampUp = RampUp.parse('8 bar, 6 @ 70%', barKg: 20);
    Widget card(double? target) => MaterialApp(
      home: Scaffold(
        body: RampUpCard(
          rampUp: rampUp,
          perSide: false,
          targetWeight: target,
          isDone: (_) => false,
          onTargetChanged: (_) {},
          onToggle: (_) {},
        ),
      ),
    );

    await tester.pumpWidget(card(null));
    await tester.pumpWidget(card(60));
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '60',
    );
    expect(find.text('6 powt. × 42,5 kg'), findsOneWidget);
  });
}
