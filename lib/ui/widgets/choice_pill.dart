import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Słowo do wyboru jednym dotknięciem, np. sprzęt albo miara intensywności.
/// Na liczby jest [ChoiceBox].
class ChoicePill extends StatelessWidget {
  const ChoicePill({
    super.key,
    required this.label,
    required this.isSelected,
    required this.onTap,
    this.background,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  /// Tło niewybranego, gdy stoi na karcie albo w oknie, a nie na tle ekranu.
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      showCheckmark: false,
      backgroundColor: background ?? colors.surfaceContainer,
      selectedColor: colors.secondary,
      side: BorderSide.none,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(fieldRadius),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
      labelStyle: theme.textTheme.bodyLarge?.copyWith(
        color: isSelected ? colors.onSecondary : colors.onSurface,
      ),
      onSelected: (_) => onTap(),
    );
  }
}
