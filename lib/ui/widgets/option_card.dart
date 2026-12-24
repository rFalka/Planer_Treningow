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
    required this.onTap,
  });

  /// Odstęp między kartami na liście.
  static const gap = 12.0;

  final IconData? icon;
  final String title;
  final String description;

  /// To, co stoi pod opisem, np. wykres.
  final List<Widget> details;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(18, 10, 12, 10),
        leading: icon == null
            ? null
            : Icon(icon, size: 30, color: theme.colorScheme.primary),
        title: Text(title, style: theme.textTheme.titleMedium),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [TileDescription(description), ...details],
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: onTap,
      ),
    );
  }
}
