import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../theme.dart';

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
    final colors = theme.colorScheme;
    final isSelected = option == value;
    return Tooltip(
      message: option == target ? '$label $option (cel)' : '$label $option',
      child: Semantics(
        button: true,
        selected: isSelected,
        child: Material(
          color: isSelected ? colors.secondary : colors.surfaceContainer,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(fieldRadius),
            side: option == target && !isSelected
                ? BorderSide(color: colors.secondary, width: 2)
                : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => onChanged(isSelected ? null : option),
            child: SizedBox(
              height: 48,
              child: Center(
                child: Text(
                  '$option',
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: isSelected ? colors.onSecondary : colors.onSurface,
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
