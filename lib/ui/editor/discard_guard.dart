import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';
import '../widgets/confirm_dialog.dart';

/// Pilnuje, żeby nie wyjść z formularza przez pomyłkę: gdy coś się w nim
/// zmieniło, najpierw o to pyta.
class DiscardGuard extends StatelessWidget {
  const DiscardGuard({
    super.key,
    required this.hasChanges,
    required this.message,
    required this.child,
  });

  final bool Function() hasChanges;

  /// Co przepadnie po wyjściu.
  final String message;
  final Widget child;

  Future<void> _leave(BuildContext context) async {
    final leaves =
        !hasChanges() ||
        await confirm(
          context,
          title: tr('Odrzucić zmiany?', 'Discard changes?'),
          message: message,
          action: tr('Odrzuć', 'Discard'),
          cancel: tr('Wróć do edycji', 'Keep editing'),
        );
    if (leaves && context.mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _leave(context);
    },
    child: child,
  );
}
