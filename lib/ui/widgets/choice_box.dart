import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Pole z krótką wartością do włączenia jednym kliknięciem, np. RIR albo
/// talerz.
class ChoiceBox extends StatelessWidget {
  const ChoiceBox({
    super.key,
    required this.label,
    required this.tooltip,
    required this.isSelected,
    required this.onTap,
    this.isMarked = false,
    this.background,
  });

  final String label;
  final String tooltip;
  final bool isSelected;

  /// Obwódka na niewybranym polu, np. cel RIR z planu.
  final bool isMarked;

  /// Tło niewybranego pola, gdy stoi na karcie albo w oknie, a nie na tle
  /// ekranu.
  final Color? background;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        selected: isSelected,
        child: Material(
          color: isSelected
              ? colors.secondary
              : background ?? colors.surfaceContainer,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(fieldRadius),
            side: isMarked && !isSelected
                ? BorderSide(color: colors.secondary, width: 2)
                : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              height: 48,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: isSelected
                            ? colors.onSecondary
                            : colors.onSurface,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
