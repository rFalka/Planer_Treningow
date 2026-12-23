import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';
import 'circle_button.dart';

/// Gdzie na zapisie z zegarka leży protokół i przyciski do przesuwania go.
class PlacementRow extends StatelessWidget {
  const PlacementRow({super.key, required this.text, required this.onShifted});

  final String text;

  /// Dostaje, o ile przesunąć; ujemne znaczy wcześniej.
  final ValueChanged<Duration> onShifted;

  static const _step = Duration(seconds: 5);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      spacing: 8,
      children: [
        Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
        CircleButton(
          icon: Icons.remove_rounded,
          tooltip: tr('Przesuń o 5 s wcześniej', 'Move 5 s earlier'),
          background: theme.colorScheme.surfaceContainerHighest,
          onPressed: () => onShifted(-_step),
        ),
        CircleButton(
          icon: Icons.add_rounded,
          tooltip: tr('Przesuń o 5 s później', 'Move 5 s later'),
          background: theme.colorScheme.surfaceContainerHighest,
          onPressed: () => onShifted(_step),
        ),
      ],
    );
  }
}
