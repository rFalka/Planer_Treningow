import 'package:material_ui/material_ui.dart';

/// Pokazuje błędy przy polach i przewija do pierwszego z góry. Zwraca, czy
/// jakiś był.
bool showFormErrors(FormState form) {
  final invalid = form.validateGranularly().toList();
  if (invalid.isEmpty) return false;
  double top(FormFieldState<Object?> field) =>
      (field.context.findRenderObject()! as RenderBox)
          .localToGlobal(Offset.zero)
          .dy;
  invalid.sort((a, b) => top(a).compareTo(top(b)));
  Scrollable.ensureVisible(invalid.first.context, alignment: 0.1);
  return true;
}
