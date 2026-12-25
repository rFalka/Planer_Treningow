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
    this.isOpenEnded = false,
  });

  final String label;

  /// Cel z planu; `null`, gdy go nie ma, np. w kalkulatorze.
  final int? target;
  final int? value;
  final ValueChanged<int?> onChanged;

  /// Czy dodać na końcu wartość „albo więcej”, np. „5+” w lekkiej serii, po
  /// której zostaje dużo zapasu.
  final bool isOpenEnded;

  int get _last => max(4, (target ?? 0) + 1) + (isOpenEnded ? 1 : 0);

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
        for (var option = 0; option <= _last; option++)
          Expanded(child: _chip(theme, option)),
      ],
    );
  }

  Widget _chip(ThemeData theme, int option) {
    final isSelected = option == value;
    final text = isOpenEnded && option == _last ? '$option+' : '$option';
    return ChoiceBox(
      label: text,
      tooltip: option == target
          ? tr('$label $option (cel)', '$label $option (target)')
          : '$label $text',
      isSelected: isSelected,
      isMarked: option == target,
      onTap: () => onChanged(isSelected ? null : option),
    );
  }
}
