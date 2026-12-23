import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';
import '../theme.dart';
import '../widgets/circle_button.dart';
import '../widgets/confirm_dialog.dart';

/// Pasek formularza na cały ekran: zamknięcie bez zapisu i tytuł na środku.
class FormBar extends StatelessWidget implements PreferredSizeWidget {
  const FormBar({super.key, required this.title, required this.onClose});

  final String title;
  final VoidCallback onClose;

  static const _height = 64.0;

  @override
  Size get preferredSize => const Size.fromHeight(_height);

  @override
  Widget build(BuildContext context) => AppBar(
    toolbarHeight: _height,
    leadingWidth: screenPadding + 44,
    leading: Padding(
      padding: const EdgeInsets.only(left: screenPadding),
      child: Center(
        child: CircleButton(
          icon: Icons.close_rounded,
          tooltip: tr('Zamknij bez zapisu', 'Close without saving'),
          onPressed: onClose,
        ),
      ),
    ),
    title: Text(title),
    // Odstęp po prawej trzyma tytuł na środku.
    actions: const [SizedBox(width: screenPadding + 44)],
  );
}

/// Pyta, czy porzucić niezapisane zmiany w ćwiczeniu.
Future<bool> confirmDiscard(BuildContext context) => confirm(
  context,
  title: tr('Odrzucić zmiany?', 'Discard changes?'),
  message: tr(
    'To ćwiczenie nie zostało jeszcze zapisane.',
    'This exercise has not been saved yet.',
  ),
  action: tr('Odrzuć', 'Discard'),
  cancel: tr('Wróć do edycji', 'Keep editing'),
);
