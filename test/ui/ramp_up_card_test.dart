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

  testWidgets('przy masie ciała podaje obciążenie, a niżej samą masę ciała', (
    tester,
  ) async {
    final rampUp = RampUp.parse('5 BW, 4 @ 70%, 3 @ 85%');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RampUpCard(
            rampUp: rampUp,
            perSide: false,
            targetWeight: 23.75,
            usesBodyweight: true,
            bodyWeightKg: 80.5,
            stepKg: 1.25,
            isDone: (_) => false,
            onTargetChanged: (_) {},
            onToggle: (_) {},
          ),
        ),
      ),
    );
    expect(find.text('Obciążenie'), findsOneWidget);
    expect(
      find.text(
        'Procenty liczą się od masy ciała (80,5 kg) razem z obciążeniem.',
      ),
      findsOneWidget,
    );
    expect(find.text('5 powt. · masa ciała'), findsOneWidget);
    expect(find.text('4 powt. · masa ciała'), findsOneWidget);
    expect(find.text('3 powt. · masa ciała + 7,5 kg'), findsOneWidget);
  });
}
