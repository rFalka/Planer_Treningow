import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';
import '../theme.dart';
import '../widgets/circle_button.dart';

/// Pasek formularza na cały ekran: zamknięcie bez zapisu i tytuł na środku.
class FormBar extends StatelessWidget implements PreferredSizeWidget {
  const FormBar({super.key, required this.title});

  final String title;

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
          // Tak samo jak cofnięcie w telefonie, więc formularz może zapytać
          // o niezapisane zmiany.
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
    ),
    title: Text(title),
    // Odstęp po prawej trzyma tytuł na środku.
    actions: const [SizedBox(width: screenPadding + 44)],
  );
}
