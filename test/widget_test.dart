import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/main.dart';

void main() {
  testWidgets('aplikacja się uruchamia', (tester) async {
    await tester.pumpWidget(const PlannerApp());
    expect(find.text('Planer Treningów'), findsOneWidget);
  });
}
