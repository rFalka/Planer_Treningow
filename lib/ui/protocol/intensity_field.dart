import 'package:material_ui/material_ui.dart';

import '../../domain/intensity.dart';
import '../../domain/language.dart';
import '../theme.dart';
import 'intensity_sheet.dart';
import 'value_cell.dart';

/// Komórka z intensywnością odcinka. Dotknięcie otwiera okno z miarami.
class IntensityField extends StatelessWidget {
  const IntensityField({
    super.key,
    required this.label,
    required this.intensity,
    required this.onChanged,
    this.isOptional = true,
  });

  /// Czego dotyczy, np. „Przerwa”.
  final String label;
  final Intensity? intensity;
  final ValueChanged<Intensity?> onChanged;

  /// Czy można jej nie podać. W wysiłku części głównej zastępuje to „tempo
  /// docelowe”.
  final bool isOptional;

  Future<void> _choose(BuildContext context) async {
    final chosen = await chooseIntensity(
      context,
      title: tr('Intensywność: $label', 'Intensity: $label'),
      current: intensity,
      isOptional: isOptional,
    );
    if (chosen != null) onChanged(chosen.intensity);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final text = intensity?.label;
    return Semantics(
      button: true,
      label: tr('Intensywność: $label', 'Intensity: $label'),
      value: text,
      excludeSemantics: true,
      onTap: () => _choose(context),
      child: Material(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(fieldRadius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _choose(context),
          child: Container(
            constraints: const BoxConstraints(minHeight: ValueCell.height),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                text ?? tr('intensywność', 'intensity'),
                style: text == null
                    ? theme.textTheme.bodyLarge?.copyWith(color: colors.outline)
                    : theme.textTheme.titleMedium,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
