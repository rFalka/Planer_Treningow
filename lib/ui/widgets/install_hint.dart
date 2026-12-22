import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';
import '../browser.dart';
import 'lighter_week_note.dart';

/// Czy pokazać [InstallHint]: Safari na iPhonie albo iPadzie, otwarty jako
/// zwykła strona, i wskazówka jeszcze nie schowana.
bool get showsInstallHint =>
    kIsWeb &&
    isAppleTouchDevice &&
    !runsFromHomeScreen &&
    !installHintDismissed;

/// Jak dodać aplikację do ekranu początkowego iPhone'a.
///
/// Safari usuwa dane strony, której nie otwiera się przez 7 dni używania
/// przeglądarki. Aplikacja z ekranu początkowego liczy tylko dni, w które
/// się jej używa, więc plany i historia nie znikną po urlopie.
class InstallHint extends StatelessWidget {
  const InstallHint({super.key, required this.onHide});

  final VoidCallback onHide;

  @override
  Widget build(BuildContext context) => InfoNote(
    icon: Icons.ios_share_rounded,
    title: tr(
      'Dodaj Planer do ekranu początkowego',
      'Add Planer to your Home Screen',
    ),
    text: tr(
      'W Safari: Udostępnij, a potem „Do ekranu początkowego”. Planer '
          'otworzy się na całym ekranie, zadziała bez internetu, a dane nie '
          'znikną po tygodniu bez otwierania.',
      'In Safari: Share, then “Add to Home Screen”. Planer will '
          'open full screen and work offline, and your data will not '
          'disappear after a week without opening it.',
    ),
    action: TextButton(onPressed: onHide, child: Text(tr('Ukryj', 'Hide'))),
  );
}
