import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';
import '../theme.dart';

/// Dolny pasek ekranów z wiadomością do wysłania: „Wyślij…” i „Kopiuj”.
///
/// Na komputerze nie ma systemowego udostępniania, więc kopiowanie jest tam
/// jedynym i głównym przyciskiem.
class SendBar extends StatelessWidget {
  const SendBar({super.key, required this.onSend, required this.onCopy});

  /// `null`, gdy nie ma systemowego udostępniania.
  final VoidCallback? onSend;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final style = FilledButton.styleFrom(minimumSize: const Size(64, 56));
    const copyIcon = Icon(Icons.copy_rounded);
    final copyLabel = Text(tr('Kopiuj wiadomość', 'Copy message'));
    return SafeArea(
      minimum: const EdgeInsets.all(screenPadding),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          if (onSend case final send?) ...[
            FilledButton.icon(
              onPressed: send,
              style: style,
              icon: const Icon(Icons.ios_share_rounded),
              label: Text(tr('Wyślij…', 'Send…')),
            ),
            FilledButton.tonalIcon(
              onPressed: onCopy,
              style: style,
              icon: copyIcon,
              label: copyLabel,
            ),
          ] else
            FilledButton.icon(
              onPressed: onCopy,
              style: style,
              icon: copyIcon,
              label: copyLabel,
            ),
        ],
      ),
    );
  }
}
