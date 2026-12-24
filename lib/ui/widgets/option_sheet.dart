import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'option_card.dart';

/// Otwiera od dołu okno z opcjami i zwraca wybraną; `null`, gdy użytkownik
/// je zamknął. Treść z [builder] to zwykle [OptionList].
Future<T?> showOptionSheet<T>(BuildContext context, WidgetBuilder builder) {
  final colors = Theme.of(context).colorScheme;
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    // Tło ekranu, żeby karty odcinały się od niego tak jak w Narzędziach.
    backgroundColor: colors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: sheetBorderRadius,
      // Czarne okno na czarnym ekranie nie miałoby widocznego początku.
      side: colors.brightness == Brightness.dark
          ? BorderSide(color: colors.outlineVariant)
          : BorderSide.none,
    ),
    builder: builder,
  );
}

/// Treść okna z opcjami: tytuł, a pod nim karty.
class OptionList extends StatelessWidget {
  const OptionList({super.key, required this.title, required this.children});

  final String title;

  /// Karty i to, co stoi między nimi, np. nazwy grup.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ListView(
    shrinkWrap: true,
    padding: EdgeInsets.fromLTRB(
      screenPadding,
      0,
      screenPadding,
      // Ostatnia karta kończy się nad paskiem systemu na dole ekranu.
      max(24, MediaQuery.paddingOf(context).bottom + OptionCard.gap),
    ),
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Text(title, style: Theme.of(context).textTheme.titleLarge),
      ),
      for (final child in children) ...[
        const SizedBox(height: OptionCard.gap),
        child,
      ],
    ],
  );
}
