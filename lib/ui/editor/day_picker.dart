import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';
import '../../domain/weekday.dart';
import '../widgets/choice_box.dart';

/// Wybór dnia tygodnia jednym dotknięciem. Ponowne dotknięcie usuwa wybór, bo
/// trening nie musi mieć dnia, chyba że dzień jest potrzebny ([isRequired]).
class DayPicker extends StatelessWidget {
  const DayPicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.isRequired = false,
  });

  final Weekday? value;
  final ValueChanged<Weekday?> onChanged;
  final bool isRequired;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Text(
          isRequired
              ? tr('Dzień', 'Day')
              : tr('Dzień (opcjonalnie)', 'Day (optional)'),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        Row(
          spacing: 4,
          children: [
            for (final day in Weekday.values)
              Expanded(
                child: ChoiceBox(
                  label: day.shortLabel,
                  tooltip: day.label,
                  isSelected: day == value,
                  background: theme.colorScheme.surfaceContainerHighest,
                  onTap: () =>
                      onChanged(day == value && !isRequired ? null : day),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
