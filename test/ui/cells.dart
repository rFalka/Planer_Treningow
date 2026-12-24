import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/ui/protocol/intensity_field.dart';
import 'package:planer_treningow/ui/protocol/value_cell.dart';

// Komórki kreatora w testach. Znajduje je się po nazwie dla czytnika ekranu.

/// Pole do pisania w komórce [label], np. „Przerwa: długość”.
Finder cell(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (widget) => widget is ValueCell && widget.label == label,
  ),
  matching: find.byType(TextField),
);

/// Komórka z intensywnością odcinka [label].
Finder intensityCell(String label) => find.byWidgetPredicate(
  (widget) => widget is IntensityField && widget.label == label,
);

extension CellTester on WidgetTester {
  String textIn(String label) =>
      widget<TextField>(cell(label)).controller!.text;

  Future<void> enterCell(String label, String text) async {
    await ensureVisible(cell(label));
    await enterText(cell(label), text);
    await pumpAndSettle();
  }

  /// Otwiera okno intensywności komórki [label] i wybiera [choice].
  Future<void> chooseIntensity(String label, String choice) async {
    await ensureVisible(intensityCell(label));
    await pumpAndSettle();
    await tap(intensityCell(label));
    await pumpAndSettle();
    final option = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.text(choice),
    );
    await ensureVisible(option);
    await tap(option);
    await pumpAndSettle();
  }

  /// Dodaje element części głównej z listy układów albo, przy [isStudied],
  /// z badań.
  Future<void> addPart(String name, {bool isStudied = false}) async {
    final add = find.text('Dodaj element części głównej');
    await ensureVisible(add);
    await pumpAndSettle();
    await tap(add);
    await pumpAndSettle();
    if (isStudied) {
      await tap(find.text('Z badań'));
      await pumpAndSettle();
    }
    final sheet = find.byType(BottomSheet);
    final template = find.descendant(of: sheet, matching: find.text(name));
    await scrollUntilVisible(
      template,
      120,
      scrollable: find
          .descendant(of: sheet, matching: find.byType(Scrollable))
          .first,
    );
    await tap(template);
    await pumpAndSettle();
  }
}
