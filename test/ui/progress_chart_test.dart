import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/ui/widgets/progress_chart.dart';

void main() {
  Future<void> show(WidgetTester tester, List<double> values) =>
      tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProgressChart(
              points: [
                for (final (index, value) in values.indexed)
                  (date: DateTime(2026, 6, 1 + index), value: value),
              ],
              describe: (value) => '$value',
            ),
          ),
        ),
      );

  testWidgets('rysuje każdy zakres wartości, także ujemnych i równych', (
    tester,
  ) async {
    for (final values in const [
      [100.0, 105.0, 110.0],
      [100.0, 100.0],
      [0.0, 0.0],
      [-3.0, -3.0],
      [-4.2, 1.5, -0.1],
      [3.912, 3.914],
      [80.0],
    ]) {
      await show(tester, values);
      expect(tester.takeException(), isNull, reason: '$values');
    }
  });
}
