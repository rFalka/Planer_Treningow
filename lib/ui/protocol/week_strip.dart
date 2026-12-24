import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';
import '../../domain/plan_block.dart';
import '../../domain/protocol_draft.dart';
import '../theme.dart';

/// Pasek tygodni nad częścią główną. Wybrany tydzień widać w komórkach pod
/// spodem, a kropka oznacza tydzień, w którym coś się zmienia.
class WeekStrip extends StatelessWidget {
  const WeekStrip({
    super.key,
    required this.weeks,
    required this.main,
    required this.selected,
    required this.onSelected,
    required this.onReset,
  });

  final BlockWeeks weeks;
  final WeeklyDraft main;

  /// Wybrany tydzień bloku, od 1.
  final int selected;
  final ValueChanged<int> onSelected;

  /// Przywraca tygodniowi część główną z poprzedniego.
  final VoidCallback onReset;

  /// Numer tygodnia w całym planie.
  int _numberOf(int week) => weeks.first + week - 1;

  bool get _isChanged => selected > 1 && main.isOwn(selected);

  String get _explanation {
    if (_isChanged) {
      return tr(
        'Zmiana od tygodnia ${_numberOf(selected)}. Przechodzi na dalsze '
            'tygodnie.',
        'Changed from week ${_numberOf(selected)}. Later weeks follow it.',
      );
    }
    if (selected == 1) {
      return tr(
        'Wybierz dalszy tydzień, żeby coś w nim zmienić.',
        'Choose a later week to change something in it.',
      );
    }
    final source = _numberOf(main.sourceOf(selected));
    return tr(
      'Tak jak w tygodniu $source. Zmień komórki, a zmiana przejdzie też na '
          'dalsze tygodnie.',
      'Same as week $source. Change the cells and later weeks will follow.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Row(
          spacing: 12,
          children: [
            Text(tr('Tydzień', 'Week'), style: theme.textTheme.bodyLarge),
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  spacing: 8,
                  children: [
                    for (var week = 1; week <= weeks.count; week++)
                      _week(theme, week),
                  ],
                ),
              ),
            ),
          ],
        ),
        // Stała wysokość: przycisk pojawia się po pierwszej zmianie, a komórki
        // pod palcem nie mogą się wtedy przesunąć.
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            spacing: 8,
            children: [
              Expanded(
                child: Text(
                  _explanation,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (_isChanged)
                TextButton(
                  onPressed: onReset,
                  child: Text(tr('Usuń zmianę', 'Remove change')),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _week(ThemeData theme, int week) {
    final colors = theme.colorScheme;
    final isSelected = week == selected;
    final isChanged = week > 1 && main.isOwn(week);
    final color = isSelected ? colors.onSecondary : colors.onSurface;
    final number = _numberOf(week);
    return Semantics(
      button: true,
      selected: isSelected,
      label: isChanged
          ? tr('Tydzień $number, ze zmianą', 'Week $number, changed')
          : tr('Tydzień $number', 'Week $number'),
      excludeSemantics: true,
      onTap: () => onSelected(week),
      child: Material(
        color: isSelected ? colors.secondary : colors.surfaceContainer,
        borderRadius: BorderRadius.circular(fieldRadius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onSelected(week),
          child: SizedBox.square(
            dimension: 48,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Text(
                  '$number',
                  style: theme.textTheme.titleMedium?.copyWith(color: color),
                ),
                if (isChanged)
                  Positioned(
                    bottom: 6,
                    child: CircleAvatar(radius: 3, backgroundColor: color),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
