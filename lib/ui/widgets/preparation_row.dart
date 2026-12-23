import 'package:material_ui/material_ui.dart';

import '../../domain/app_settings.dart';
import '../../domain/language.dart';
import 'value_stepper.dart';

/// Ustawienie czasu na wejście w pozycję.
class PreparationRow extends StatelessWidget {
  const PreparationRow(this.preparation, {super.key, required this.onChanged});

  final Duration preparation;
  final ValueChanged<Duration> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final seconds = preparation.inSeconds;
    final value = seconds == 0 ? tr('brak', 'none') : '$seconds s';
    final label = tr('Przygotowanie', 'Get ready time');
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 14,
      children: [
        Flexible(
          child: Text(
            label,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        ValueStepper(
          value: value,
          semanticsLabel: '$label: $value',
          lessTooltip: tr('Krótsze przygotowanie', 'Less time to get ready'),
          moreTooltip: tr('Dłuższe przygotowanie', 'More time to get ready'),
          onLess: preparation > Duration.zero
              ? () => onChanged(preparation - AppSettings.preparationStep)
              : null,
          onMore: preparation < AppSettings.maxPreparation
              ? () => onChanged(preparation + AppSettings.preparationStep)
              : null,
        ),
      ],
    );
  }
}
