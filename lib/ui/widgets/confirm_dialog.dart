import 'package:material_ui/material_ui.dart';

/// Pyta o potwierdzenie. Zamknięcie okna bez wyboru oznacza rezygnację.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  required String cancel,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(action),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
