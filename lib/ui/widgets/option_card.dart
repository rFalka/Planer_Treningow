import 'package:material_ui/material_ui.dart';

import 'tile_description.dart';

/// Karta z jedną opcją do wyboru, np. narzędziem albo układem treningu.
///
/// Karta odcina się od tła ekranu, więc na liście widać, gdzie kończy się
/// jedna opcja, a zaczyna następna.
class OptionCard extends StatelessWidget {
  const OptionCard({
    super.key,
    this.icon,
    required this.title,
    required this.description,
    this.details = const [],
    this.trailing = const Icon(Icons.chevron_right_rounded),
    this.isSpacious = false,
    required this.onTap,
  });

  /// Odstęp między kartami na liście.
  static const gap = 12.0;

  final IconData? icon;
  final String title;
  final String description;

  /// To, co stoi pod opisem, np. wykres.
  final List<Widget> details;

  /// Znak albo przycisk z prawej.
  final Widget trailing;

  /// Czy zostawić więcej miejsca nad tytułem i pod treścią. W oknach z długą
  /// listą szkoda na to ekranu.
  final bool isSpacious;
  final VoidCallback onTap;

  static const _spacious = EdgeInsets.fromLTRB(18, 22, 12, 22);

  /// U góry mniej, bo litery tytułu zaczynają się niżej niż jego wiersz.
  static const _compact = EdgeInsets.fromLTRB(18, 10, 12, 12);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: ListTile(
        contentPadding: isSpacious ? _spacious : _compact,
        // Wysokość wynika z treści i odstępów podanych wyżej.
        minVerticalPadding: 0,
        minTileHeight: 0,
        leading: icon == null
            ? null
            : Icon(icon, size: 30, color: theme.colorScheme.primary),
        title: Text(title, style: theme.textTheme.titleMedium),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [TileDescription(description), ...details],
        ),
        trailing: trailing,
        onTap: onTap,
      ),
    );
  }
}
