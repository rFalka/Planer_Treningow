import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';

/// Jednostka za liczbą w komórce, którą zmienia się z krótkiego menu.
class UnitMenu<T extends Object> extends StatelessWidget {
  const UnitMenu({
    super.key,
    required this.value,
    required this.values,
    required this.labelOf,
    required this.nameOf,
    required this.onSelected,
    this.isWide = false,
    this.tooltip,
  });

  final T value;
  final List<T> values;

  /// Skrót widoczny w komórce, np. „min”.
  final String Function(T value) labelOf;

  /// Pełna nazwa do menu, np. „minuty”.
  final String Function(T value) nameOf;
  final ValueChanged<T> onSelected;

  /// Czy wypełnia całą komórkę, gdy nie ma w niej liczby, np. „bar”.
  final bool isWide;

  /// Opis dla czytnika ekranu; bez niego „Jednostka: …”.
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final label = labelOf(value);
    return PopupMenuButton<T>(
      tooltip: tooltip ?? tr('Jednostka: $label', 'Unit: $label'),
      initialValue: value,
      onSelected: onSelected,
      itemBuilder: (_) => [
        for (final value in values)
          PopupMenuItem(value: value, child: Text(nameOf(value))),
      ],
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 14, 6, 14),
        child: Row(
          mainAxisSize: isWide ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: isWide
                  ? theme.textTheme.titleMedium
                  : theme.textTheme.bodyMedium?.copyWith(color: muted),
            ),
            Icon(Icons.expand_more_rounded, size: 18, color: muted),
          ],
        ),
      ),
    );
  }
}
