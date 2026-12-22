import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';
import 'choice_box.dart';

/// Wybór RIR jednym kliknięciem. Ponowne kliknięcie usuwa wybór, bo podanie
/// RIR jest opcjonalne. Cel z planu ma obwódkę.
class ReserveChips extends StatelessWidget {
  const ReserveChips({
    super.key,
    required this.label,
    this.target,
    required this.value,
    required this.onChanged,
  });

  final String label;

  /// Cel z planu; `null`, gdy go nie ma, np. w kalkulatorze.
  final int? target;
  final int? value;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      spacing: 8,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            label,
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        for (var option = 0; option <= max(4, (target ?? 0) + 1); option++)
          Expanded(child: _chip(theme, option)),
      ],
    );
  }

  Widget _chip(ThemeData theme, int option) {
    final isSelected = option == value;
    return ChoiceBox(
      label: '$option',
      tooltip: option == target
          ? tr('$label $option (cel)', '$label $option (target)')
          : '$label $option',
      isSelected: isSelected,
      isMarked: option == target,
      onTap: () => onChanged(isSelected ? null : option),
    );
  }
}
