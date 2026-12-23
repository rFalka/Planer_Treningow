import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';
import 'circle_button.dart';

/// Wyniki części serii obok siebie, np. 2, 2 i 1, każdy z własnymi
/// przyciskami. Zero to część, której nie było.
class PartsEditor extends StatelessWidget {
  const PartsEditor({
    super.key,
    required this.label,
    required this.values,
    required this.nameOf,
    required this.onChanged,
  });

  final String label;
  final List<int> values;

  /// Nazwa części dla czytnika ekranu, np. „Mini-seria 2”.
  final String Function(int index) nameOf;
  final void Function(int index, int value) onChanged;

  static const _buttonSize = 44.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
        child: Column(
          spacing: 10,
          children: [
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 14,
              runSpacing: 14,
              children: [
                for (var index = 0; index < values.length; index++)
                  _part(theme, index),
              ],
            ),
            Text(
              label,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _part(ThemeData theme, int index) {
    final value = values[index];
    final name = nameOf(index);
    final background = theme.colorScheme.surfaceContainerHighest;
    return SizedBox(
      width: _buttonSize + 4,
      child: Column(
        spacing: 4,
        children: [
          CircleButton(
            icon: Icons.add_rounded,
            tooltip: tr('$name: więcej', '$name: more'),
            size: _buttonSize,
            background: background,
            onPressed: () => onChanged(index, value + 1),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '$value',
              semanticsLabel: '$name: $value',
              style: theme.textTheme.headlineMedium?.copyWith(
                color: value == 0 ? theme.colorScheme.outline : null,
              ),
            ),
          ),
          CircleButton(
            icon: Icons.remove_rounded,
            tooltip: tr('$name: mniej', '$name: less'),
            size: _buttonSize,
            background: background,
            onPressed: value > 0 ? () => onChanged(index, value - 1) : null,
          ),
        ],
      ),
    );
  }
}
