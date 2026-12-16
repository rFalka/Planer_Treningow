import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Przełącznik kilku widoków lub rodzajów; wybrany ma jaśniejsze tło.
class SegmentedPills extends StatelessWidget implements PreferredSizeWidget {
  const SegmentedPills({
    super.key,
    required this.labels,
    required this.selected,
    required this.onSelected,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;

  static const _padding = 3.0;

  @override
  Size get preferredSize => const Size.fromHeight(46);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isLight = colors.brightness == Brightness.light;
    return Container(
      height: preferredSize.height,
      padding: const EdgeInsets.all(_padding),
      decoration: BoxDecoration(
        color: isLight
            ? colors.surfaceContainerHighest
            : colors.surfaceContainer,
        borderRadius: BorderRadius.circular(fieldRadius),
      ),
      child: Row(
        children: [
          for (final (index, label) in labels.indexed)
            Expanded(
              child: _segment(
                theme,
                label,
                isSelected: index == selected,
                activeColor: isLight
                    ? colors.surfaceContainer
                    : const Color(0xFF5A5A5F),
                onTap: () => onSelected(index),
              ),
            ),
        ],
      ),
    );
  }

  Widget _segment(
    ThemeData theme,
    String label, {
    required bool isSelected,
    required Color activeColor,
    required VoidCallback onTap,
  }) => Semantics(
    button: true,
    selected: isSelected,
    child: Material(
      color: isSelected ? activeColor : Colors.transparent,
      borderRadius: BorderRadius.circular(fieldRadius - _padding),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  color: isSelected
                      ? theme.colorScheme.onSurface
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
